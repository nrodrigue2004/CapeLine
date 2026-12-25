--!strict
-- GetUp: where a thrown robot or person stands back up (nate, 2026-12-24: enemies and NPCs knocked into a ragdoll "must
-- get back up properly" and keep fighting; "never stay stuck on the ground, in walls or on ledges"). Pure: the robots'
-- sim (EnemySim), the citizens' (CitizenSim) and the Lune tests use the same planner; numbers in
-- Config.Brawl.ragdoll.getUp.
-- A spot is good when its floor is no wall for the body (nothing within its radius stands more than a step over it), it is
-- dry (unless the body lives in the sea), inside its room, and at least one way off it can be walked. The planner takes
-- the spot it lies on when that is good, else the nearest good one round it (rings and spokes), else the last floor it
-- stood on, else its home. It always answers, after a bounded number of looks.

local GetUp = {}

export type Env = {
	heightAt: (number, number, number?) -> number, -- the top of the ground, roof or wall at (x, z) for a body at height y
	water: ((number, number, number) -> boolean)?,
	waterTop: number?,
	bounds: { number }?, -- { x0, x1, z0, z1 }
	sea: boolean?,
}
export type Spot = { x: number, y: number, z: number, how: string, looks: number } -- y: the floor

local WAYS = 8

-- Is (x, z) a floor a body of this radius can stand on, its feet now at `feet`? Returns the floor's height or nil.
-- anyDrop: the floor may be any distance below (the spot it lies on: it is at rest there already)
function GetUp.floorOk(G: any, env: Env, x: number, z: number, feet: number, radius: number): number?
	local b = env.bounds
	if b and (x < b[1] or x > b[2] or z < b[3] or z > b[4]) then
		return nil
	end
	local h = env.heightAt(x, z, feet)
	if h ~= h or h > feet + G.stepUp then
		return nil -- a wall or a roof over it
	end
	if not env.sea and env.water then
		if env.water(x, (env.waterTop or h) + 1, z) or env.water(x, h + 1, z) then
			return nil
		end
	end
	for i = 1, WAYS do
		local a = i / WAYS * math.pi * 2
		if env.heightAt(x + math.cos(a) * radius, z + math.sin(a) * radius, h) > h + G.stepUp then
			return nil -- a wall through the body
		end
	end
	return h
end

-- Can a body walk off this floor some way? (a pit whose sides are all over a step is a trap)
function GetUp.wayOut(G: any, env: Env, x: number, z: number, floor: number, radius: number): boolean
	for i = 1, WAYS do
		local a = i / WAYS * math.pi * 2
		local cx, cz = math.cos(a), math.sin(a)
		local at, ok = floor, true
		for s = 1, math.ceil(radius) + 5 do
			local h = env.heightAt(x + cx * s, z + cz * s, at)
			if h > at + G.stepUp then
				ok = false
				break
			end
			at = h
		end
		if ok then
			return true
		end
	end
	return false
end

local function good(G: any, env: Env, x: number, z: number, feet: number, radius: number): number?
	local h = GetUp.floorOk(G, env, x, z, feet, radius)
	return if h and GetUp.wayOut(G, env, x, z, h, radius) then h else nil
end

export type Last = { x: number, y: number, z: number } -- a floor point

-- Where the body lying at (x, z) with its feet at `feet` stands up. last: the last floor it stood on; home: where it
-- belongs. Never nil
function GetUp.plan(
	G: any,
	env: Env,
	x: number,
	feet: number,
	z: number,
	radius: number,
	last: Last?,
	home: Last?
): Spot
	local looks = 1
	local h = good(G, env, x, z, feet, radius)
	if h then
		return { x = x, y = h, z = z, how = "here", looks = looks }
	end
	-- from a pit it may climb: a floor up to `deep` over the feet counts as long as it is no roof (the rings' floors are
	-- measured from its own height and from the last floor's)
	local tops = { feet }
	if last and last.y > feet and last.y - feet <= G.deep then
		table.insert(tops, last.y)
	end
	for _, r in G.rings do
		local bestD, bx, by, bz = math.huge, nil, nil, nil
		for i = 1, G.spokes do
			local a = i / G.spokes * math.pi * 2
			local px, pz = x + math.cos(a) * r, z + math.sin(a) * r
			for _, top in tops do
				looks += 1
				local f = good(G, env, px, pz, top, radius)
				if f and f >= feet - G.fallMax then
					-- of a ring's good spots, the one nearest to where it last stood (it climbs back out the way it came)
					local d = if last then (px - last.x) ^ 2 + (pz - last.z) ^ 2 else 0
					if d < bestD then
						bestD, bx, by, bz = d, px, f, pz
					end
				end
			end
		end
		if bx then
			return { x = bx, y = by :: number, z = bz :: number, how = "near", looks = looks }
		end
	end
	for _, p in { last or false, home or false } do
		if p then
			looks += 1
			local f = good(G, env, p.x, p.z, p.y, radius)
			if f then
				return { x = p.x, y = f, z = p.z, how = if p == last then "back" else "home", looks = looks }
			end
		end
	end
	-- nowhere is good by the book: the last floor it is known to have stood on
	local p = last or home or { x = x, y = env.heightAt(x, z, feet), z = z }
	return { x = p.x, y = p.y, z = p.z, how = "last", looks = looks }
end

return GetUp
