--!strict
-- Travel: the pure rules for safehouses and fast travel (spec: Movement kit > Fast travel; Defeat and death;
-- Banking; Remote events Move.FastTravel, Bank.Deposit, Respawn.Choose). Servers and Lune tests share them.
-- * Discovered beacons and visited safehouses are bit masks on the character (bit id - 1).
-- * canTravel: the beacon exists and is discovered, the hero is out of combat, not already travelling, not in a
--   scene (the HQ, a friend's HQ, a mission pocket, the prologue, the creator: each has its own way out, and a
--   flight out of one left the hero in the city still in that scene), and the 20 s cooldown is over.
-- * flightPath: the 3 s skippable flight's arc (the hero flies it on its own device; the server sets it down at
--   the end). routeGap: how far a point is off that arc (MoveGuard's check while the hero flies it).
-- * deposit: every on-hand Credit goes to the bank (only on-hand Credits can move in PvP, M8).
-- * respawnAt: a defeat respawns at the nearest visited safehouse; a join at the last chosen one.

local Travel = {}

function Travel.has(mask: number, id: number): boolean
	return id >= 1 and id <= 31 and bit32.btest(mask, bit32.lshift(1, id - 1))
end

function Travel.add(mask: number, id: number): number
	if id < 1 or id > 31 then
		return mask
	end
	return bit32.bor(mask, bit32.lshift(1, id - 1))
end

function Travel.count(mask: number): number
	local n = 0
	while mask ~= 0 do
		n += bit32.band(mask, 1)
		mask = bit32.rshift(mask, 1)
	end
	return n
end

export type TravelState = {
	beacons: number, -- discovered mask
	inCombat: boolean,
	traveling: boolean,
	readyAt: number, -- clock time the cooldown ends
	now: number,
	scene: string?, -- the hero's scene (hero.scene), nil out in the city
}

function Travel.canTravel(worldCfg: any, s: TravelState, beaconId: number): (boolean, string?)
	local exists = false
	for _, b in worldCfg.beacons do
		if b.id == beaconId then
			exists = true
		end
	end
	if not exists then
		return false, "no beacon"
	end
	if not Travel.has(s.beacons, beaconId) then
		return false, "undiscovered"
	end
	return Travel.canGo(s)
end

-- The discovered beacon to fast travel to for a far target (boss fights pass 2, 2026-11-20: a new hero who cannot fly
-- taps the boss on the MAP): the found beacon nearest the target, only when it saves at least `minGain` studs over
-- where the hero stands (flat distances). Returns the beacon and its distance to the target, or nil.
function Travel.nearestFound(
	beacons: { { id: number, x: number, z: number } },
	mask: number,
	tx: number,
	tz: number,
	hx: number,
	hz: number,
	minGain: number
): ({ id: number, x: number, z: number }?, number?)
	local best, bestD = nil, math.huge
	for _, b in beacons do
		if Travel.has(mask, b.id) then
			local d = math.sqrt((b.x - tx) ^ 2 + (b.z - tz) ^ 2)
			if d < bestD then
				best, bestD = b, d
			end
		end
	end
	local mine = math.sqrt((hx - tx) ^ 2 + (hz - tz) ^ 2)
	if best and bestD + minGain <= mine then
		return best, bestD
	end
	return nil, nil
end

-- The rules every fast travel shares, a beacon's or a spot's (the costume contest's stage, fix-flow 2026-11-19):
-- not mid-flight, not in a scene (the HQ, a visit, a pocket, the prologue), not fighting, and the cooldown over
function Travel.canGo(s: TravelState): (boolean, string?)
	if s.traveling then
		return false, "traveling"
	end
	if s.scene ~= nil then
		return false, "scene"
	end
	if s.inCombat then
		return false, "combat"
	end
	if s.now < s.readyAt then
		return false, "cooldown"
	end
	return true, nil
end

-- Where a fast travel to beacon b sets the hero down (their root): beside the post, just above the disc, so the
-- body never starts inside the post or the roof (BeaconService and the travel audit's test share it)
function Travel.arrival(worldCfg: any, b: { x: number, y: number, z: number }): (number, number, number)
	return b.x + 4, b.y + worldCfg.beacon.arriveAbove, b.z + 4
end

-- May a trip that started at trip.started still land? Not when something else moved the hero after it began
-- (a mission pocket, the HQ, a contest pad: SafehouseService.place stamps hero.placedAt), so the landing
-- never pulls a hero back out of where the game just put them.
function Travel.landOk(trip: { started: number }, placedAt: number?): boolean
	return placedAt == nil or placedAt <= trip.started
end

-- A point on the fast-travel flight at fraction t (0..1): up to a cruise height, across, then down
function Travel.flightPath(
	fromX: number,
	fromY: number,
	fromZ: number,
	toX: number,
	toY: number,
	toZ: number,
	t: number
): (number, number, number)
	t = math.clamp(t, 0, 1)
	local dist = math.sqrt((toX - fromX) ^ 2 + (toZ - fromZ) ^ 2)
	local cruise = math.max(fromY, toY) + math.clamp(dist * 0.15, 40, 260)
	local x = fromX + (toX - fromX) * t
	local z = fromZ + (toZ - fromZ) * t
	-- a smooth hump: the base line plus a sine bump that reaches cruise height in the middle
	local base = fromY + (toY - fromY) * t
	local bump = math.sin(t * math.pi) * (cruise - (fromY + toY) / 2)
	return x, base + bump, z
end

-- How far a point is from the whole flight arc (the hero flies the route itself since the gap polish,
-- 2026-11-19, so other players see it leave and arrive): the nearest of `steps` straight pieces along it.
-- MoveGuard lets a travelling hero move freely while this stays within the beacon's routeSlack. Any point
-- along the arc counts (lag only puts the hero earlier on it), never a point off it.
function Travel.routeGap(
	fromX: number,
	fromY: number,
	fromZ: number,
	toX: number,
	toY: number,
	toZ: number,
	x: number,
	y: number,
	z: number,
	steps: number?
): number
	local n = steps or 32
	local best = math.huge
	local ax, ay, az = Travel.flightPath(fromX, fromY, fromZ, toX, toY, toZ, 0)
	for i = 1, n do
		local bx, by, bz = Travel.flightPath(fromX, fromY, fromZ, toX, toY, toZ, i / n)
		local dx, dy, dz = bx - ax, by - ay, bz - az
		local len2 = dx * dx + dy * dy + dz * dz
		local u = if len2 > 1e-6
			then math.clamp(((x - ax) * dx + (y - ay) * dy + (z - az) * dz) / len2, 0, 1)
			else 0
		local px, py, pz = ax + dx * u - x, ay + dy * u - y, az + dz * u - z
		best = math.min(best, math.sqrt(px * px + py * py + pz * pz))
		ax, ay, az = bx, by, bz
	end
	return best
end

-- Has a hero at height y fallen out of the world? (polish pass 2, 2026-11-23; Config.World.fallCatch)
function Travel.fellOut(worldCfg: any, y: number): boolean
	local f = worldCfg.fallCatch
	return f ~= nil and y < f.below
end

-- Move every on-hand Credit into the bank; returns the amount moved
function Travel.deposit(currency: { [string]: any }): number
	local moved = math.max(0, math.floor(currency.credits or 0))
	currency.credits = 0
	currency.banked = (currency.banked or 0) + moved
	return moved
end

-- Where a hero respawns. safehouses: { [id] = { x, z } }. visited: mask. last: lastSafehouse (0 = none).
-- deathX/deathZ given: the nearest visited (or the home) safehouse to that spot. Otherwise the last one.
function Travel.respawnAt(
	safehouses: { [number]: any },
	visited: number,
	last: number,
	home: number,
	deathX: number?,
	deathZ: number?
): number
	if deathX == nil or deathZ == nil then
		if last ~= 0 and safehouses[last] then
			return last
		end
		return home
	end
	local best, bestD = home, math.huge
	for id, s in safehouses do
		if id == home or id == last or Travel.has(visited, id) then
			local d = (s.x - deathX) ^ 2 + (s.z - (deathZ :: number)) ^ 2
			if d < bestD then
				best, bestD = id, d
			end
		end
	end
	return best
end

return Travel
