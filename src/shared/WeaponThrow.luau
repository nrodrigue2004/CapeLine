--!strict
-- WeaponThrow: throw the weapon in your hand (nate's overhaul doc 3D, 2026-12-25: "Weapon throw"; he asked for it on
-- 12-24 too). Pure: the server walks the path to hit things, every device draws the same path from the same numbers.
-- Numbers in Config.Brawl.weapon: a style for each weapon family.
-- * stick: it flies straight and sticks in the first robot past its pierce, or in the wall; that robot reels
-- * bounce: off the first robot to the next ones near, then off the ground
-- * curve: out along an arc and back without stopping (the Exotics)
-- Then it comes home: called, or by itself after `stay` seconds, hitting what it passes on the way for less.

local WeaponThrow = {}

export type P = { x: number, y: number, z: number }
export type Cand = { id: number, x: number, y: number, z: number, r: number }
export type Leg = {
	fx: number,
	fy: number,
	fz: number,
	tx: number,
	ty: number,
	tz: number,
	time: number,
	hit: number?,
}
export type Plan = {
	kind: string,
	legs: { Leg },
	hits: { number }, -- the ids in the order it hits them (stick: the last is where it stuck)
	stuck: number?, -- the robot it is stuck in
	x: number, -- where it rests
	y: number,
	z: number,
	time: number,
	back: boolean, -- it is already on its way home at the end (a curve)
}

-- The style of a weapon family ("fists", "one", ...), a plain row for one not listed
function WeaponThrow.style(W: any, family: string?): any
	return (family and W.styles[family]) or W.styles.one
end

local function dist(ax: number, ay: number, az: number, bx: number, by: number, bz: number): number
	local dx, dy, dz = ax - bx, ay - by, az - bz
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- The candidates a straight flight passes within radius of, nearest first: { cand, along }
function WeaponThrow.sweep(
	from: P,
	to: P,
	radius: number,
	cands: { Cand },
	skip: { [number]: boolean }?
): { { c: Cand, along: number } }
	local dx, dy, dz = to.x - from.x, to.y - from.y, to.z - from.z
	local len = math.sqrt(dx * dx + dy * dy + dz * dz)
	local out = {}
	if len < 1e-3 then
		return out
	end
	dx, dy, dz = dx / len, dy / len, dz / len
	for _, c in cands do
		if skip and skip[c.id] then
			continue
		end
		local px, py, pz = c.x - from.x, c.y - from.y, c.z - from.z
		local along = math.clamp(px * dx + py * dy + pz * dz, 0, len)
		if dist(px, py, pz, dx * along, dy * along, dz * along) <= radius + c.r then
			table.insert(out, { c = c, along = along })
		end
	end
	table.sort(out, function(a, b)
		if a.along == b.along then
			return a.c.id < b.c.id
		end
		return a.along < b.along
	end)
	return out
end

-- The flight out. clear: how far the way is free along the aim (a wall), at most the style's range
function WeaponThrow.plan(
	W: any,
	family: string?,
	from: P,
	dir: P,
	clear: number,
	cands: { Cand },
	groundY: ((number, number, number) -> number)?
): Plan
	local S = WeaponThrow.style(W, family)
	local l = math.sqrt(dir.x ^ 2 + dir.y ^ 2 + dir.z ^ 2)
	local ux, uy, uz = 0, 0, -1
	if l > 1e-4 then
		ux, uy, uz = dir.x / l, dir.y / l, dir.z / l
	end
	local range = math.max(3, math.min(S.range, clear))
	local ex, ey, ez = from.x + ux * range, from.y + uy * range, from.z + uz * range
	local legs: { Leg } = {}
	local hits: { number } = {}
	local total = 0
	local cx, cy, cz = from.x, from.y, from.z
	local function leg(x: number, y: number, z: number, hit: number?)
		local t = math.max(0.05, dist(cx, cy, cz, x, y, z) / W.speed)
		table.insert(legs, { fx = cx, fy = cy, fz = cz, tx = x, ty = y, tz = z, time = t, hit = hit })
		total += t
		cx, cy, cz = x, y, z
	end
	local passed = WeaponThrow.sweep(from, { x = ex, y = ey, z = ez }, S.radius, cands)
	local stuck: number? = nil
	local seen: { [number]: boolean } = {}
	if S.kind == "stick" then
		for i, h in passed do
			if i > S.pierce + 1 then
				break
			end
			table.insert(hits, h.c.id)
			seen[h.c.id] = true
			if i == S.pierce + 1 then
				stuck = h.c.id
				leg(h.c.x, h.c.y, h.c.z, h.c.id)
				break
			end
			leg(from.x + ux * h.along, from.y + uy * h.along, from.z + uz * h.along, h.c.id)
		end
		if not stuck then
			leg(ex, ey, ez)
		end
	elseif S.kind == "curve" then
		for i, h in passed do
			if i > S.pierce + 1 then
				break
			end
			table.insert(hits, h.c.id)
		end
		leg(ex, ey, ez)
	else
		local first = passed[1]
		if first then
			table.insert(hits, first.c.id)
			seen[first.c.id] = true
			leg(first.c.x, first.c.y, first.c.z, first.c.id)
		else
			leg(ex, ey, ez)
		end
	end
	-- the bounces: on to the nearest one near that it has not hit
	if S.bounces > 0 and #hits > 0 then
		for _ = 1, S.bounces do
			local best, bestD = nil, W.bounceReach
			for _, c in cands do
				if not seen[c.id] then
					local d = dist(cx, cy, cz, c.x, c.y, c.z)
					if d <= bestD then
						best, bestD = c, d
					end
				end
			end
			if not best then
				break
			end
			seen[best.id] = true
			stuck = nil
			table.insert(hits, best.id)
			leg(best.x, best.y, best.z, best.id)
			if S.kind == "stick" then
				stuck = best.id
			end
		end
	end
	if S.kind == "bounce" then
		-- it drops where it ends
		local gy = if groundY then groundY(cx, cy, cz) else 0
		if cy - gy > 1.5 then
			leg(cx + ux * 2, gy + 0.6, cz + uz * 2)
		end
	end
	return {
		kind = S.kind,
		legs = legs,
		hits = hits,
		stuck = stuck,
		x = cx,
		y = cy,
		z = cz,
		time = total,
		back = S.kind == "curve",
	}
end

-- Where it is `t` seconds into the plan
function WeaponThrow.at(plan: Plan, t: number): (number, number, number)
	for _, l in plan.legs do
		if t <= l.time then
			local u = math.clamp(t / l.time, 0, 1)
			return l.fx + (l.tx - l.fx) * u, l.fy + (l.ty - l.fy) * u, l.fz + (l.tz - l.fz) * u
		end
		t -= l.time
	end
	return plan.x, plan.y, plan.z
end

-- The way home: seconds, and what it passes (never the ones it just hit are left out: it is a second cut)
function WeaponThrow.home(W: any, family: string?, from: P, to: P, cands: { Cand }): (number, { number })
	local S = WeaponThrow.style(W, family)
	local ids = {}
	for i, h in WeaponThrow.sweep(from, to, S.radius, cands) do
		if i > 4 then
			break
		end
		table.insert(ids, h.c.id)
	end
	return math.max(0.12, dist(from.x, from.y, from.z, to.x, to.y, to.z) / W.back), ids
end

return WeaponThrow
