--!strict
-- MagnetRules: the Magnetism path's rules as plain maths (Elemental, 2026-11-21; nate: "I feel like we are missing
-- shapeshifting, sound, energy, magnetism", the Mix pick), so Lune tests what the server (CombatService,
-- ThrowService) and the devices (Fx.MagnetFx, EnemyRenderer) do.
-- * metal: robots are machines, so a move with `metal` bites that much harder on them; players are not metal and
--   take the plain hit.
-- * strip: Plate Ripper's robots take `value` more until `untilT` (robots only). A new strip never weakens or
--   shortens a mark that is already stronger or longer. While stripped, a robot's shell is drawn as if it had lost
--   all its plates (stripHealth: every device shows the endoskeleton).
-- * cone: which street things (cars, lamp posts, signs, benches...) a pull or a push reaches: in range, inside the
--   cone round the flat aim, nearest first, at most `max` (the caps keep throws inside the server's and the
--   phones' budgets).
-- * partners: Polarity Flip's robots round the one it hit, nearest first, at most `max`, never the hit one.
-- * vortex: where Iron Maelstrom's ball of scrap comes down: round the centre in a small ring, one spot each.

local MagnetRules = {}

export type Mark = { untilT: number, value: number }
export type Spot = { id: number, x: number, y: number, z: number }

-- The damage multiplier of a move on a target: robots (machines) take `metal` more, players the plain hit
function MagnetRules.metalMult(eff: any, robot: boolean): number
	if robot and eff.metal then
		return 1 + eff.metal
	end
	return 1
end

-- Mark robot `id` stripped: value more damage until untilT; keeps the stronger value and the later end
function MagnetRules.strip(book: { [number]: Mark }, id: number, value: number, untilT: number)
	local m = book[id]
	if m then
		m.value = math.max(m.value, value)
		m.untilT = math.max(m.untilT, untilT)
	else
		book[id] = { untilT = untilT, value = value }
	end
end

-- How much more a stripped robot takes now (1 when it is not stripped)
function MagnetRules.stripMult(book: { [number]: Mark }, id: number, now: number): number
	local m = book[id]
	if m and now < m.untilT then
		return 1 + m.value
	end
	return 1
end

-- Drop the marks that ended
function MagnetRules.sweep(book: { [number]: Mark }, now: number)
	for id, m in book do
		if now >= m.untilT then
			book[id] = nil
		end
	end
end

-- The health a robot's shell is drawn at (RobotDamage.count): its own, or while stripped low enough that every
-- plate is off (1 - stripBy: the endoskeleton shows); never higher than its own
function MagnetRules.stripHealth(health: number, stripped: boolean, stripBy: number): number
	if stripped then
		return math.min(health, 1 - stripBy)
	end
	return health
end

-- Is (x, z) inside the flat cone from (ox, oz) along (dx, dz), `range` long and `cone` degrees wide?
function MagnetRules.inCone(
	ox: number,
	oz: number,
	dx: number,
	dz: number,
	x: number,
	z: number,
	range: number,
	cone: number
): boolean
	local vx, vz = x - ox, z - oz
	local d = math.sqrt(vx * vx + vz * vz)
	if d > range then
		return false
	end
	if d < 1e-3 then
		return true
	end
	local fl = math.sqrt(dx * dx + dz * dz)
	if fl < 1e-3 then
		return true
	end
	local cos = (vx * dx + vz * dz) / (d * fl)
	return cos >= math.cos(math.rad(cone / 2))
end

-- The street things in the cone, nearest first, at most max: spots { id, x, y, z } (busy ones already left out)
function MagnetRules.coneTargets(
	spots: { Spot },
	ox: number,
	oz: number,
	dx: number,
	dz: number,
	range: number,
	cone: number,
	max: number
): { number }
	local list = {}
	for _, s in spots do
		if MagnetRules.inCone(ox, oz, dx, dz, s.x, s.z, range, cone) then
			local vx, vz = s.x - ox, s.z - oz
			table.insert(list, { id = s.id, d = vx * vx + vz * vz })
		end
	end
	table.sort(list, function(a, b)
		if a.d == b.d then
			return a.id < b.id
		end
		return a.d < b.d
	end)
	local out = {}
	for i = 1, math.min(max, #list) do
		table.insert(out, list[i].id)
	end
	return out
end

-- The things within `radius` of (cx, cz), nearest first, at most max (Iron Maelstrom's vortex)
function MagnetRules.nearTargets(
	spots: { Spot },
	cx: number,
	cz: number,
	radius: number,
	max: number
): { number }
	return MagnetRules.coneTargets(spots, cx, cz, 0, 0, radius, 360, max)
end

-- Polarity Flip's partners: robots (candidates { id, x, y, z, hero? }) within radius of the hit one, nearest first,
-- at most max; never the hit one and never a player (players are not metal)
function MagnetRules.partners(cands: { any }, hit: any, radius: number, max: number): { any }
	local list = {}
	for _, c in cands do
		if c.id ~= hit.id and c.hero == nil then
			local dx, dy, dz = c.x - hit.x, c.y - hit.y, c.z - hit.z
			local d = dx * dx + dy * dy + dz * dz
			if d <= radius * radius then
				table.insert(list, { c = c, d = d })
			end
		end
	end
	table.sort(list, function(a, b)
		if a.d == b.d then
			return a.c.id < b.c.id
		end
		return a.d < b.d
	end)
	local out = {}
	for i = 1, math.min(max, #list) do
		table.insert(out, list[i].c)
	end
	return out
end

-- How many street things a Repel Wave flings: its row's, one more at full charge, never past the cap
function MagnetRules.flingCount(eff: any, cap: number): number
	local n = eff.fling or 0
	if (eff.chargedBig or 0) >= 1 then
		n += 1
	end
	return math.clamp(n, 0, cap)
end

-- Where thing k of n comes down after Iron Maelstrom (a ring round the centre, `spread` studs out), flat offsets
function MagnetRules.vortexSpot(k: number, n: number, spread: number): (number, number)
	if n <= 1 then
		return 0, 0
	end
	local a = (k - 1) / n * math.pi * 2
	return math.cos(a) * spread, math.sin(a) * spread
end

-- A metal move's find for analytics: the kind it was (pull, fling, vortex) and how many things it moved
function MagnetRules.metalKind(eff: any): string
	return if eff.vortex then "vortex" elseif eff.fling then "fling" else "pull"
end

return MagnetRules
