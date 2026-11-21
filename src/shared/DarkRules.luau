--!strict
-- DarkRules: the Dark path's rules as plain maths (Mystic, 2026-11-21; nate: "For mystic we can go dark, time,
-- space, reality, soul."), so Lune tests what the server (DarkService, CombatService) and the devices (Fx.DarkFx) do.
-- * dark zones: Pitch Veil and Nightfall are darkness for their time. A sneaking hero inside one counts as in shade
--   (StealthService), an Umbra Walk cast from inside one goes further (shadeRange), and a device whose player stands
--   inside sees the dusk. A zone carries its caster's solo key (a private run's are its own, like EnemySim's).
-- * Umbra Walk's reach: the row's range, times shadeRange when the hero starts in shade.
-- * drain (Night Siphon): a share of the damage dealt heals the caster, at most `cap` of its max health a hit, never
--   past max, a smaller share off a player (pvpDrain).
-- * fear (Dread Pulse): where a frightened robot runs (away from the dread's source), the same on server and tests.

local DarkRules = {}

export type Zone = { x: number, y: number, z: number, r: number, untilT: number, solo: number? }

-- Add a dark zone (at most `most` kept: the oldest goes first, so a spammer never grows the list)
function DarkRules.add(
	zones: { Zone },
	x: number,
	y: number,
	z: number,
	r: number,
	untilT: number,
	solo: number?,
	most: number?
)
	table.insert(zones, { x = x, y = y, z = z, r = r, untilT = untilT, solo = solo })
	while #zones > (most or 32) do
		table.remove(zones, 1)
	end
end

-- Drop zones that ended
function DarkRules.sweep(zones: { Zone }, now: number)
	for i = #zones, 1, -1 do
		if zones[i].untilT <= now then
			table.remove(zones, i)
		end
	end
end

-- Is (x, y, z) inside a live zone with this solo key? (a sphere, so a hero flying high over a veil is not in it)
function DarkRules.inside(
	zones: { Zone },
	x: number,
	y: number,
	z: number,
	now: number,
	solo: number?
): boolean
	for _, zn in zones do
		if zn.untilT > now and zn.solo == solo then
			local dx, dy, dz = x - zn.x, y - zn.y, z - zn.z
			if dx * dx + dy * dy + dz * dz <= zn.r * zn.r then
				return true
			end
		end
	end
	return false
end

-- Umbra Walk's range: the row's, times shadeRange from shade
function DarkRules.walkRange(range: number, shadeRange: number?, shaded: boolean): number
	if shaded and shadeRange and shadeRange > 1 then
		return range * shadeRange
	end
	return range
end

-- What a drain heals: share of dealt (pvpShare off a player), at most cap x maxHealth, never past max health
function DarkRules.drainHeal(
	dealt: number,
	share: number?,
	pvpShare: number?,
	cap: number?,
	health: number,
	maxHealth: number,
	pvp: boolean
): number
	local s = if pvp then (pvpShare or 0) else (share or 0)
	if dealt <= 0 or s <= 0 or dealt ~= dealt or dealt == math.huge then
		return 0
	end
	local amount = dealt * s
	if cap and cap > 0 then
		amount = math.min(amount, maxHealth * cap)
	end
	return math.max(0, math.min(amount, maxHealth - health))
end

-- Where a frightened robot at (x, z) heads, running `dist` studs away from the dread at (fx, fz)
function DarkRules.fleeTo(x: number, z: number, fx: number, fz: number, dist: number): (number, number)
	local dx, dz = x - fx, z - fz
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 1e-3 then
		dx, dz, d = 0, 1, 1
	end
	return x + dx / d * dist, z + dz / d * dist
end

return DarkRules
