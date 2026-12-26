--!strict
-- TitanMarch: the giant robot's way through the city (nate 2026-12-25: "it marches through the city stepping on cars and
-- smashing buildings, and you must stop it before downtown"; Config.Boss.bosses.<id>.march). The path is made from the
-- map by name: it lands on open ground at the far side of a named district (the buildings' `district`), walks to the edge
-- of Downtown on the cheapest way (streets first, through buildings where that is much shorter, never through one that
-- may not break nor over water), and what it reaches is the block named after the nearest Downtown safehouse. Nothing
-- here is a fixed coordinate, so it follows the map wherever the districts go. Pure: Lune tests it.

local TitanMarch = {}

export type Box = { id: number, x: number, z: number, sx: number, sz: number, top: number, pinned: boolean }
export type Plan = {
	points: { { number } }, -- { x, z }, the landing first, the last one what it must not reach
	y: number,
	length: number,
	from: string, -- the district it lands in
	to: string, -- the district it walks to
	block: string, -- the block it reaches
	smashes: number, -- buildings its path runs through
}
-- what the plan reads of the world: standing buildings near a point, the ground's height, the names
export type Map = {
	buildings: { { x: number, z: number, district: string? } },
	safehouses: { [number]: { x: number, z: number, name: string } },
	near: (number, number, number) -> { Box },
	ground: (number, number) -> number, -- the ground (or the roof) at a point
	wet: ((number, number) -> boolean)?,
	groundY: number,
	limit: number, -- half the map's size
	keep: ((number, number, number) -> boolean)?, -- true where its body may never go (a safehouse, a beacon)
}

-- The plan's view of a built world (WorldMap.build): `near` is the city's standing boxes (BuildingState.boxesNear over its
-- book), `ground` its height map (WorldMap.heightAt). Safehouse pads and beacons are kept clear, the sea is wet.
function TitanMarch.mapOf(
	Config: any,
	world: any,
	near: (number, number, number) -> { Box },
	ground: (number, number) -> number
): Map
	local gy = Config.City.ground.y
	local keep: { { number } } = {}
	for _, s in world.safehouses do
		table.insert(keep, { s.x, s.z, Config.World.safehouse.pad / 2 + 6 })
	end
	return {
		buildings = world.buildings,
		safehouses = world.safehouses,
		near = near,
		ground = ground,
		groundY = gy,
		limit = Config.City.mapSize / 2,
		wet = function(x: number, z: number): boolean
			return ground(x, z) < gy - 1.5
		end,
		keep = function(x: number, z: number, r: number): boolean
			for _, k in keep do
				if (x - k[1]) ^ 2 + (z - k[2]) ^ 2 < (k[3] + r) ^ 2 then
					return true
				end
			end
			return false
		end,
	}
end

local function dist(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

-- A district's box and middle, from its buildings
function TitanMarch.district(map: Map, name: string): any?
	local x0, x1, z0, z1, n = math.huge, -math.huge, math.huge, -math.huge, 0
	local sx, sz = 0, 0
	for _, b in map.buildings do
		if b.district == name then
			x0, x1 = math.min(x0, b.x), math.max(x1, b.x)
			z0, z1 = math.min(z0, b.z), math.max(z1, b.z)
			sx += b.x
			sz += b.z
			n += 1
		end
	end
	if n == 0 then
		return nil
	end
	return { x0 = x0, x1 = x1, z0 = z0, z1 = z1, x = sx / n, z = sz / n, n = n }
end

-- Studs a second on the march, from its path's length: the whole way in march.time seconds at the share of its time it
-- really walks
function TitanMarch.speed(M: any, length: number): number
	return math.clamp(length / (M.time * M.swing), M.speed[1], M.speed[2])
end

local BLOCKED = math.huge

-- what a cell of the grid costs to walk: a street 1, a building's body more (it smashes through), a pinned building, a
-- kept spot or water never
local function costAt(map: Map, x: number, z: number, r: number): number
	if math.abs(x) > map.limit - r or math.abs(z) > map.limit - r then
		return BLOCKED
	end
	if (map.wet and map.wet(x, z)) or (map.keep and map.keep(x, z, r)) then
		return BLOCKED
	end
	local cost = 1
	for _, b in map.near(x, z, r + 8) do
		local dx = math.max(math.abs(x - b.x) - b.sx / 2, 0)
		local dz = math.max(math.abs(z - b.z) - b.sz / 2, 0)
		local d2 = dx * dx + dz * dz
		if b.pinned then
			if d2 < (r + 6) ^ 2 then
				return BLOCKED
			end
		elseif d2 < r * r * 0.4 then
			cost += 2.2 + math.min(b.top, 200) / 80 -- a tower is worth a detour, a shop is not
		end
	end
	return cost
end

-- The cheapest way from (ax, az) to (bx, bz) on a grid of `cell` studs, corners smoothed; nil when there is none
function TitanMarch.path(
	map: Map,
	ax: number,
	az: number,
	bx: number,
	bz: number,
	cell: number,
	bodyR: number,
	most: number?
): { { number } }?
	local costs: { [number]: number } = {}
	local W = 4096
	local function key(i: number, j: number): number
		return (i + W) * W * 2 + (j + W)
	end
	local function cost(i: number, j: number): number
		local k = key(i, j)
		local c = costs[k]
		if not c then
			c = costAt(map, ax + i * cell, az + j * cell, bodyR)
			costs[k] = c
		end
		return c
	end
	local gi, gj = math.floor((bx - ax) / cell + 0.5), math.floor((bz - az) / cell + 0.5)
	local open: { { number } } = {} -- a binary heap of { f, i, j }
	local function push(n: { number })
		table.insert(open, n)
		local c = #open
		while c > 1 do
			local p = c // 2
			if open[p][1] <= open[c][1] then
				break
			end
			open[p], open[c] = open[c], open[p]
			c = p
		end
	end
	local function pop(): { number }
		local top = open[1]
		local last = table.remove(open) :: { number }
		if #open > 0 then
			open[1] = last
			local p = 1
			while true do
				local l, r, m = p * 2, p * 2 + 1, p
				if open[l] and open[l][1] < open[m][1] then
					m = l
				end
				if open[r] and open[r][1] < open[m][1] then
					m = r
				end
				if m == p then
					break
				end
				open[p], open[m] = open[m], open[p]
				p = m
			end
		end
		return top
	end
	local g: { [number]: number } = { [key(0, 0)] = 0 }
	local came: { [number]: { number } } = {}
	local done: { [number]: boolean } = {}
	push({ dist(0, 0, gi, gj), 0, 0 })
	local looked = 0
	while #open > 0 do
		local n = pop()
		local i, j = n[2], n[3]
		local k = key(i, j)
		if i == gi and j == gj then
			local out = { { bx, bz } }
			local at: { number }? = came[k]
			while at do
				table.insert(out, 1, { ax + at[1] * cell, az + at[2] * cell })
				at = came[key(at[1], at[2])]
			end
			return TitanMarch.smooth(map, out, bodyR)
		end
		if not done[k] then
			done[k] = true
			looked += 1
			if looked > (most or 9000) then
				return nil
			end
			for di = -1, 1 do
				for dj = -1, 1 do
					if di ~= 0 or dj ~= 0 then
						local c = cost(i + di, j + dj)
						if i + di == gi and j + dj == gj and c == BLOCKED then
							c = 4
						end
						if c < BLOCKED then
							local nk = key(i + di, j + dj)
							local ng = g[k] + c * (if di ~= 0 and dj ~= 0 then 1.42 else 1)
							if ng < (g[nk] or math.huge) then
								g[nk] = ng
								came[nk] = { i, j }
								push({ ng + dist(i + di, j + dj, gi, gj), i + di, j + dj })
							end
						end
					end
				end
			end
		end
	end
	return nil
end

-- Drop the points a straight walk makes needless (no dearer than the way round), keep the rest
function TitanMarch.smooth(map: Map, pts: { { number } }, bodyR: number): { { number } }
	if #pts <= 2 then
		return pts
	end
	local out = { pts[1] }
	local i = 1
	while i < #pts do
		local far = i + 1
		for k = math.min(#pts, i + 9), i + 2, -1 do
			local a, b = pts[i], pts[k]
			local n = math.max(1, math.ceil(dist(a[1], a[2], b[1], b[2]) / (bodyR * 0.8)))
			local ok = true
			for s = 0, n do
				local f = s / n
				if costAt(map, a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, bodyR) > 1 then
					ok = false
					break
				end
			end
			if ok then
				far = k
				break
			end
		end
		table.insert(out, pts[far])
		i = far
	end
	return out
end

function TitanMarch.length(pts: { { number } }): number
	local n = 0
	for i = 2, #pts do
		n += dist(pts[i - 1][1], pts[i - 1][2], pts[i][1], pts[i][2])
	end
	return n
end

-- An open spot for its feet near (x, z), rings outward
local function open(map: Map, x: number, z: number, r: number, reach: number): (number?, number?)
	for ring = 0, math.ceil(reach / 16) do
		for k = 0, (if ring == 0 then 0 else 11) do
			local a = k / 12 * math.pi * 2 + ring * 0.4
			local qx, qz = x + math.cos(a) * ring * 16, z + math.sin(a) * ring * 16
			if costAt(map, qx, qz, r) == 1 and map.ground(qx, qz) <= map.groundY + 3 then
				return qx, qz
			end
		end
	end
	return nil, nil
end

-- One march for a boss: M is its Config.Boss march, bodyR its footprint, (px, pz) the Downtown plaza, rng its dice.
-- Tries the districts from a random one on; nil when no way exists (the boss then fights where it always did).
function TitanMarch.plan(map: Map, M: any, bodyR: number, px: number, pz: number, rng: any): Plan?
	local town = TitanMarch.district(map, M.to)
	if not town then
		return nil
	end
	local pre = math.clamp(M.prefer or #M.from, 1, #M.from)
	local first = rng:int(1, pre)
	for t = 0, #M.from - 1 do
		local name = M.from[if t < pre then (first - 1 + t) % pre + 1 else t + 1]
		local d = TitanMarch.district(map, name)
		if d then
			-- where Downtown begins on that side: the point of its box nearest the district, a little inside
			local ex = math.clamp(d.x, town.x0 + 40, town.x1 - 40)
			local ez = math.clamp(d.z, town.z0 + 40, town.z1 - 40)
			local dx, dz = d.x - ex, d.z - ez
			local l = math.sqrt(dx * dx + dz * dz)
			if l > 1 then
				dx, dz = dx / l, dz / l
			else
				dx, dz = 1, 0
			end
			local gx, gz = open(map, ex, ez, bodyR, 120)
			-- the landing: the district's far side, pulled in to maxFrom of the plaza and to the longest path
			local reach = math.abs(dx) * (d.x1 - d.x0) / 2 + math.abs(dz) * (d.z1 - d.z0) / 2
			local want = math.clamp(l + reach, M.length[1], M.length[2] * 0.85)
			while want > 200 and dist(ex + dx * want, ez + dz * want, px, pz) > M.maxFrom - 40 do
				want -= 30
			end
			local sx, sz = open(map, ex + dx * want, ez + dz * want, bodyR, 160)
			if gx and gz and sx and sz and dist(sx, sz, px, pz) <= M.maxFrom then
				local pts = TitanMarch.path(map, sx, sz, gx, gz, M.cell, bodyR)
				local len = if pts then TitanMarch.length(pts) else 0
				if pts and len >= M.length[1] * 0.75 and len <= M.length[2] * 1.4 then
					local block, bd = M.to, math.huge
					for _, s in map.safehouses do
						local sd = dist(s.x, s.z, gx, gz)
						if
							s.x >= town.x0 - 60
							and s.x <= town.x1 + 60
							and s.z >= town.z0 - 60
							and s.z <= town.z1 + 60
							and sd < bd
						then
							block, bd = s.name, sd
						end
					end
					local hit: { [number]: boolean } = {}
					local n = 0
					for i = 2, #pts do
						local a, b = pts[i - 1], pts[i]
						local steps = math.max(1, math.ceil(dist(a[1], a[2], b[1], b[2]) / 8))
						for s = 0, steps do
							local f = s / steps
							local x, z = a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f
							for _, box in map.near(x, z, bodyR) do
								local ox = math.max(math.abs(x - box.x) - box.sx / 2, 0)
								local oz = math.max(math.abs(z - box.z) - box.sz / 2, 0)
								if not hit[box.id] and ox * ox + oz * oz < bodyR * bodyR then
									hit[box.id] = true
									n += 1
								end
							end
						end
					end
					return {
						points = pts,
						y = map.groundY,
						length = len,
						from = name,
						to = M.to,
						block = block,
						smashes = n,
					}
				end
			end
		end
	end
	return nil
end

return TitanMarch
