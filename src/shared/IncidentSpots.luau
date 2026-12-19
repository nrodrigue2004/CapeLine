--!strict
-- IncidentSpots: where incidents, contracts and events can happen, from the world data (WorldMap.build).
-- Pure so Lune checks every spot is real: streets are open ground, towers and signs are real hub buildings,
-- the tram runs on a tram line toward the end of the line, roof chases hop between nearby roofs, and the
-- cat sits on a Docks crane.
-- * kinds(world, x, z, radius): which spot kinds exist near a point
-- * find(world, kind, x, z, minD, maxD, rng): one spot of that kind, or nil

local WorldMap = if script then require(script.Parent.WorldMap) else (require :: any)("./WorldMap")

local IncidentSpots = {}

export type Spot = {
	kind: string,
	x: number,
	y: number,
	z: number,
	building: number?, -- the building it is on or at
	points: { { number } }?, -- balconies, roof hops or a path: { x, y, z }
	dir: { number }?, -- the tram's travel direction { dx, dz } and the distance to the gap in [3]
	roofs: { number }?, -- (polish pass 37) a roof chase's buildings, start first
}

-- (polish pass 37) the buildings a live site stands on or at: held whole (a shell: walls break, pillars, roof and
-- storeys stand) while it runs, as a side quest's roof is (BuildingService.pin), so a nest's robots, a tower's
-- people on their balconies, a billboard and a roof chase's next roof never float over rubble mid-run
function IncidentSpots.holds(spot: Spot): { number }
	if spot.roofs then
		return table.clone(spot.roofs)
	end
	if
		spot.building
		and (spot.kind == "tower" or spot.kind == "nest" or spot.kind == "sign" or spot.kind == "roof")
	then
		return { spot.building }
	end
	return {}
end

local GROUND = 1.5 -- open ground has no roof above this

local function ground(world: any, x: number, z: number): number
	return WorldMap.heightAt(world, x, z)
end

local function inMap(Config: any, x: number, z: number): boolean
	local half = Config.City.mapSize / 2 - 60
	return math.abs(x) < half and math.abs(z) < half
end

-- gaps128 (nate: "i bring them out of water"): the Docks' harbour basin is Terrain water dug down to its floor,
-- but the height map reads it as open ground, so a Tidal surge put a citizen (and a boat's drop-off) standing on
-- the water. Water within `pad` studs of a point: the park's lake and ponds, and the harbour basin.
local function wet(Config: any, world: any, x: number, z: number, pad: number): boolean
	if world.park and world.park.wet(x, z, pad) then
		return true
	end
	local b = Config.City.docks and Config.City.docks.basin
	return b ~= nil and x > b.minX - pad and x < b.maxX + pad and z > b.minZ - pad and z < b.maxZ + pad
end
IncidentSpots.wet = wet

local function dist(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

-- A street or open-ground point minD to maxD from (x, z)
local function street(
	Config: any,
	world: any,
	x: number,
	z: number,
	minD: number,
	maxD: number,
	rng: any
): Spot?
	for _ = 1, 40 do
		local a = rng:range(0, math.pi * 2)
		local r = rng:range(minD, maxD)
		local px, pz = x + math.cos(a) * r, z + math.sin(a) * r
		-- (the park's lake, pond and reservoir are low ground too: never a street spot; 2026-11-20)
		if
			inMap(Config, px, pz)
			and not wet(Config, world, px, pz, 8)
			and ground(world, px, pz) <= GROUND
		then
			-- room around it for the robots and the ring
			local open = true
			for k = 0, 3 do
				local b = k * math.pi / 2
				if ground(world, px + math.cos(b) * 8, pz + math.sin(b) * 8) > GROUND then
					open = false
					break
				end
			end
			if open then
				return { kind = "street", x = px, y = Config.City.ground.y + 0.5, z = pz }
			end
		end
	end
	return nil
end

-- (polish pass 37, 2026-11-27) whether building id stands whole now: set on the server (BuildingService.init) to its
-- book's state; nil (tests, devices): every building stands. A tower rescue's balconies, a billboard, a roof chase's
-- hops and a sniper nest were picked on wrecks too: people and robots stood in the air over rubble, a roof chase
-- hopped over a gap that was a building.
IncidentSpots.standing = nil :: ((number) -> boolean)?
local function whole(b: any): boolean
	local f = IncidentSpots.standing
	return f == nil or f(b.id)
end
IncidentSpots.whole = whole

local function buildingsNear(
	world: any,
	x: number,
	z: number,
	minD: number,
	maxD: number,
	filter: (any) -> boolean
): { any }
	local out = {}
	for _, b in world.buildings do
		local d = dist(b.x, b.z, x, z)
		if d >= minD and d <= maxD and filter(b) and whole(b) then
			table.insert(out, b)
		end
	end
	return out
end

-- Three balcony points on the faces of a tall building, between half and 80% of its height
local function balconies(b: any, rng: any): { { number } }
	local out = {}
	local faces = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
	for i = 1, 3 do
		local f = faces[(i - 1) % 4 + 1]
		local h = b.base + (b.top - b.base) * rng:range(0.45, 0.8)
		local along = rng:range(-0.3, 0.3)
		local x = b.x + f[1] * (b.sx / 2 + 2.5) + (if f[1] == 0 then along * b.sx else 0)
		local z = b.z + f[2] * (b.sz / 2 + 2.5) + (if f[2] == 0 then along * b.sz else 0)
		table.insert(out, { x, h, z })
	end
	return out
end

-- Roof hops: from a start building to its nearest unvisited neighbours within 70 studs
local function roofPath(world: any, start: any, hops: number): ({ { number } }, { number })
	local path = { { start.x, start.top + 1, start.z } }
	local ids = { start.id }
	local used = { [start.id] = true }
	local cur = start
	for _ = 2, hops do
		local best, bestD = nil, 70
		for _, b in world.buildings do
			-- a skyscraper's crown is not a roof to land on, nor is a wreck (polish pass 37)
			if not used[b.id] and b.crown == nil and whole(b) then
				local d = dist(b.x, b.z, cur.x, cur.z)
				if d < bestD then
					best, bestD = b, d
				end
			end
		end
		if not best then
			break
		end
		used[best.id] = true
		table.insert(path, { best.x, best.top + 1, best.z })
		table.insert(ids, best.id)
		cur = best
	end
	return path, ids
end

local function tramLines(Config: any): ({ number }, any, number)
	local city = Config.City
	-- the tram lines run through the first 700 x 700 (downtown.core), where they always have
	local d = city.downtown.core or city.districts.Downtown
	local pitch = city.downtown.block + city.downtown.street
	return { d.minZ + pitch * 2, d.minZ + pitch * 4 }, d, pitch
end

-- A building whose roof can hold a nest: 30 to 150 studs tall (a climb, not a skyscraper) and at least 24
-- studs across so a squad fits
function IncidentSpots.nestOk(b: any): boolean
	local h = b.top - b.base
	return h >= 30 and h <= 150 and b.sx >= 24 and b.sz >= 24
end

-- Where a step stands at a spot: "roof" its top (a nest), "front" open ground beside its building (the
-- scaffold brace), anything else the spot itself. Returns x, y, z.
function IncidentSpots.stepAt(
	Config: any,
	world: any,
	spot: Spot,
	at: string?,
	rng: any
): (number, number, number)
	local b = spot.building and world.buildings[spot.building]
	if at == "front" and b then
		return IncidentSpots.groundNear(Config, world, b.x + b.sx / 2 + 14, b.z, 40, rng)
	end
	return spot.x, spot.y, spot.z
end

function IncidentSpots.find(
	Config: any,
	world: any,
	kind: string,
	x: number,
	z: number,
	minD: number,
	maxD: number,
	rng: any,
	opts: any?
): Spot?
	if kind == "street" or kind == "any" then
		return street(Config, world, x, z, minD, maxD, rng)
	elseif kind == "tower" then
		local list = buildingsNear(world, x, z, minD, maxD, function(b)
			return b.top - b.base >= 60
		end)
		if #list == 0 then
			return nil
		end
		local b = list[rng:int(1, #list)]
		return { kind = kind, x = b.x, y = b.base, z = b.z, building = b.id, points = balconies(b, rng) }
	elseif kind == "sign" then
		local list = buildingsNear(world, x, z, minD, maxD, function(b)
			local h = b.top - b.base
			return h >= 18
				and h <= 90
				and (b.district == "Downtown" or b.district == "OldTown" or b.district == "Uptown")
		end)
		if #list == 0 then
			return nil
		end
		local b = list[rng:int(1, #list)]
		-- the billboard leans over the street side nearest the hero
		local fx, fz = 0, 0
		if math.abs(x - b.x) / b.sx > math.abs(z - b.z) / b.sz then
			fx = if x > b.x then 1 else -1
		else
			fz = if z > b.z then 1 else -1
		end
		local ex, ez = b.x + fx * (b.sx / 2 + 1), b.z + fz * (b.sz / 2 + 1)
		return {
			kind = kind,
			x = ex + fx * 6,
			y = Config.City.ground.y + 0.5,
			z = ez + fz * 6,
			building = b.id,
			points = { { ex, b.top + 6, ez } },
			dir = { fx, fz },
		}
	elseif kind == "roof" then
		local hops = (opts and opts.hops) or 6
		local list = buildingsNear(world, x, z, minD, maxD, function(b)
			return b.top - b.base <= 80
		end)
		if #list > 0 then
			local b = list[rng:int(1, #list)]
			local path, ids = roofPath(world, b, hops)
			if #path >= 3 then
				return {
					kind = kind,
					x = b.x,
					y = b.top + 1,
					z = b.z,
					building = b.id,
					points = path,
					roofs = ids,
				}
			end
		end
		-- no roofs out here: a street chase instead
		local s = street(Config, world, x, z, minD, maxD, rng)
		if not s then
			return nil
		end
		local path = IncidentSpots.streetPath(Config, world, s.x, s.z, hops, 45, rng)
		if #path < 3 then
			return nil
		end
		s.kind = "roof"
		s.points = path
		return s
	elseif kind == "tram" then
		local lines, d, pitch = tramLines(Config)
		local options = {}
		for _, lz in lines do
			if math.abs(lz - z) <= maxD and x > d.minX - maxD and x < d.maxX + maxD then
				table.insert(options, lz)
			end
		end
		if #options == 0 then
			return nil
		end
		local lz = options[rng:int(1, #options)]
		local east = rng:chance(0.5)
		local run = (opts and opts.run) or 420
		local gapX = if east then d.maxX - pitch / 2 else d.minX + pitch / 2
		local sx = gapX + (if east then -run else run)
		return {
			kind = kind,
			x = sx,
			y = Config.City.ground.y + 0.2,
			z = lz,
			dir = { if east then 1 else -1, 0, run },
		}
	elseif kind == "nest" then
		-- a flat roof robots can stand on: a mid-rise with room up top (2026-11-17: sniper nests, swarms)
		local list = buildingsNear(world, x, z, minD, maxD, IncidentSpots.nestOk)
		if #list == 0 then
			return nil
		end
		local b = list[rng:int(1, #list)]
		local y = b.top + 1
		local ix, iz = b.sx / 2 - 4, b.sz / 2 - 4
		return {
			kind = kind,
			x = b.x,
			y = y,
			z = b.z,
			building = b.id,
			points = {
				{ b.x - ix, y, b.z - iz },
				{ b.x + ix, y, b.z - iz },
				{ b.x + ix, y, b.z + iz },
				{ b.x - ix, y, b.z + iz },
			},
		}
	elseif kind == "crane" then
		local c = world.spots.crane
		if not c or dist(c.x, c.z, x, z) > maxD then
			return nil
		end
		return { kind = kind, x = c.x, y = c.y - 4, z = c.z, points = { { c.x, c.y - 4, c.z } } }
	end
	return nil
end

-- A path over open ground from (x, z): up to `steps` legs of `len` studs, turning away from buildings
-- (the street chase and the escort truck). Every leg's middle and end are open ground.
function IncidentSpots.streetPath(
	Config: any,
	world: any,
	x: number,
	z: number,
	steps: number,
	len: number,
	rng: any
): { { number } }
	local y = Config.City.ground.y + 0.5
	local path = { { x, y, z } }
	local a = rng:range(0, math.pi * 2)
	for _ = 2, steps do
		local p = path[#path]
		local placed = false
		for try = 0, 9 do
			local turn = (if try % 2 == 0 then 1 else -1) * math.ceil(try / 2) * 0.45
			local b = a + turn + rng:range(-0.2, 0.2)
			local nx, nz = p[1] + math.cos(b) * len, p[3] + math.sin(b) * len
			local mx, mz = (p[1] + nx) / 2, (p[3] + nz) / 2
			if
				inMap(Config, nx, nz)
				and ground(world, nx, nz) <= GROUND
				and ground(world, mx, mz) <= GROUND
			then
				-- never double back onto the last leg
				local back = #path >= 2 and dist(nx, nz, path[#path - 1][1], path[#path - 1][3]) < len * 0.6
				if not back then
					table.insert(path, { nx, y, nz })
					a = b
					placed = true
					break
				end
			end
		end
		if not placed then
			break
		end
	end
	return path
end

-- How far a path of { x, y, z } points runs
function IncidentSpots.pathLength(path: { { number } }): number
	local n = 0
	for i = 2, #path do
		local a, b = path[i - 1], path[i]
		n += math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2)
	end
	return n
end

-- A drive at least `want` studs long (a side quest escort's truck; 2026-11-18 fix: a street path can stop
-- after 1 or 2 points, and a truck with nowhere to go jammed its step). `first` (a farm road) is kept when it
-- has a leg; else the longest street path from (x, z) or a street spot near it. A path still short is driven
-- back along itself until long enough, and a lone point gets a leg to the nearest open street spot.
-- Returns the path and its length (more than 0 whenever any street is near).
function IncidentSpots.drivePath(
	Config: any,
	world: any,
	x: number,
	z: number,
	steps: number,
	len: number,
	want: number,
	rng: any,
	first: { { number } }?
): ({ { number } }, number)
	local best, bestLen = { { x, Config.City.ground.y + 0.5, z } }, 0
	local function try(p: { { number } }?)
		local l = if p then IncidentSpots.pathLength(p) else -1
		if p and l > bestLen then
			best, bestLen = p, l
		end
	end
	if first and #first >= 2 then
		try(first)
	else
		try(IncidentSpots.streetPath(Config, world, x, z, steps, len, rng))
		for _ = 1, 6 do
			if bestLen >= want then
				break
			end
			local s = street(Config, world, x, z, 0, 80, rng)
			if s then
				try(IncidentSpots.streetPath(Config, world, s.x, s.z, steps, len, rng))
			end
		end
	end
	if #best < 2 then
		-- a lone point: a leg to the nearest open street spot found round it
		for _, r in { { 10, len }, { len, len * 3 } } do
			local s = street(Config, world, best[1][1], best[1][3], r[1], r[2], rng)
			if s then
				best = { best[1], { s.x, best[1][2], s.z } }
				bestLen = IncidentSpots.pathLength(best)
				break
			end
		end
	end
	if #best >= 2 and bestLen > 0 and bestLen < want then
		-- there and back along itself until long enough
		local out = table.clone(best)
		local back = #best - 1
		local dir = -1
		local total = bestLen
		while total < want do
			local a, b = out[#out], best[back]
			total += math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2)
			table.insert(out, b)
			if back == 1 or back == #best then
				dir = -dir
			end
			back += dir
		end
		best, bestLen = out, total
	end
	return best, bestLen
end

-- Which spot kinds exist within radius of (x, z) (quick checks, no rng)
function IncidentSpots.kinds(
	Config: any,
	world: any,
	x: number,
	z: number,
	radius: number
): { [string]: boolean }
	local out: { [string]: boolean } = { street = true, any = true }
	for _, b in world.buildings do
		local d = dist(b.x, b.z, x, z)
		if d <= radius and d >= 40 then
			local h = b.top - b.base
			if h >= 60 then
				out.tower = true
			end
			if
				h >= 18
				and h <= 90
				and (b.district == "Downtown" or b.district == "OldTown" or b.district == "Uptown")
			then
				out.sign = true
			end
			out.roof = true
			if IncidentSpots.nestOk(b) then
				out.nest = true
			end
		end
	end
	out.roof = true -- a street chase works anywhere
	local lines, d = tramLines(Config)
	for _, lz in lines do
		if math.abs(lz - z) <= radius and x > d.minX - radius and x < d.maxX + radius then
			out.tram = true
		end
	end
	local c = world.spots.crane
	if c and dist(c.x, c.z, x, z) <= radius then
		out.crane = true
	end
	return out
end

-- A ground point near (x, z) for a drop pad or a squad (open ground within r)
function IncidentSpots.groundNear(
	Config: any,
	world: any,
	x: number,
	z: number,
	r: number,
	rng: any
): (number, number, number)
	local s = street(Config, world, x, z, 0, r, rng)
	if s then
		return s.x, s.y, s.z
	end
	-- no open street spot: a dry point further out (never on the harbour's water), else the point itself
	s = street(Config, world, x, z, r, r * 3, rng)
	if s then
		return s.x, s.y, s.z
	end
	return x, ground(world, x, z) + 0.5, z
end

return IncidentSpots
