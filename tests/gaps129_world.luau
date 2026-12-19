-- gaps129 (2026-12-19): a small city and a scripted hero for the rival mobility tests (tests/gaps129_rivals_test.luau)
-- and the preview renders (art/duels/record.luau). Blocks of real heights on a grid of 20-stud streets, flat ground at
-- 0; the hero fights, runs off, climbs onto a roof and flies, so every kind of move comes up in a seeded minute.

local EnemySim = require("../src/shared/EnemySim")

local World = {}

-- blocks { x0, x1, z0, z1, top }: a 5 x 5 grid of 34-stud blocks, 20-stud streets, two open squares
function World.blocks(): { { number } }
	local out = {}
	local heights = {
		{ 30, 55, 0, 40, 70 },
		{ 45, 24, 60, 0, 35 },
		{ 0, 80, 0, 0, 50 },
		{ 65, 0, 0, 28, 90 },
		{ 25, 42, 75, 33, 20 },
	}
	for i = 1, 5 do
		for j = 1, 5 do
			local top = heights[i][j]
			if top > 0 then
				local x0 = -135 + (i - 1) * 54
				local z0 = -135 + (j - 1) * 54
				table.insert(out, { x0, x0 + 34, z0, z0 + 34, top })
			end
		end
	end
	return out
end

function World.heightAt(blocks: { { number } }): (number, number, number?) -> number
	return function(x: number, z: number, _y: number?): number
		for _, b in blocks do
			if x >= b[1] and x <= b[2] and z >= b[3] and z <= b[4] then
				return b[5]
			end
		end
		return 0
	end
end

-- A rival from Config.Rivals on its own suit, on the duel brain with its own path, personality and pick (as
-- RivalService sets it), made tough enough to last the run. opts: area, bounds, level, seed, mob (override), noMob
function World.rival(Config: any, sim: any, id: string, x: number, z: number, opts: any?): any
	local o = opts or {}
	local R = Config.Rivals
	local row = R.roster[id]
	local suit = if row.fly then R.suits.fly else R.suits.ground
	local cfg = Config.Enemies[suit]
	local y = if cfg.ai == "flyer"
		then sim.heightAt(x, z, 0) + 14
		else sim.heightAt(x, z, 0) + EnemySim.halfHeight(cfg)
	local e = EnemySim.spawn(sim, suit, x, y, z, o.level or 20) :: any
	e.bounds = o.bounds
	EnemySim.makeDuelist(sim, e.id, {
		path = row.path,
		pers = row.pers,
		mob = o.mob or row.mob,
		area = o.area,
		seed = o.seed,
		tierLevel = o.level or 20,
	})
	if o.noMob then
		e.duel.st.mob = nil
	end
	e.maxHealth *= o.hp or 40
	e.health = e.maxHealth
	return e
end

-- The scripted hero (a 64 s loop): fights on the street circling the middle, runs off down a street, stands on a
-- roof, then flies. hero: { id, x, y, z, alive, lx, lz, atk }; keep: a room it stays inside (x0, x1, z0, z1)
function World.heroAt(t: number, hero: any, heightAt: (number, number, number?) -> number, keep: { number }?)
	local u = t % 64
	local cx, cz = -37, -37 -- a street crossing near the middle of the grid
	local x, z, up = hero.x, hero.z, 0
	local absY: number? = nil
	if u < 22 then
		local a = u * 0.45
		x, z = cx + math.cos(a) * 8, cz + math.sin(a) * 8
		if math.floor(u * 10) % 25 == 0 then
			hero.atk = t -- swings now and then
		end
	elseif u < 32 then
		-- runs off down the street at a run, and back
		local s = if u < 27 then (u - 22) * 22 else (32 - u) * 22
		x, z = cx + 8 + s, cz
	elseif u < 46 then
		-- up onto the 24-stud block by the crossing (a leap over 1.5 s), and stays there
		local k = math.clamp((u - 32) / 1.5, 0, 1)
		x, z = cx + 8 + (-64 - (cx + 8)) * k, cz + (-64 - cz) * k
		if k < 1 then
			up = math.sin(k * math.pi) * 14
		end
	else
		-- flies (off the roof over 1.5 s into a circle over the crossing)
		local a = (u - 46) * 0.35
		local fx, fz = cx + math.cos(a) * 20, cz + math.sin(a) * 20
		local k = math.clamp((u - 46) / 1.5, 0, 1)
		x, z = -64 + (fx - -64) * k, -64 + (fz - -64) * k
		up = 26 * k
		absY = if k < 1 then (24 + 2.5) * (1 - k) + (heightAt(x, z, 0) + 2.5 + 26) * k else nil
	end
	if keep then
		x = math.clamp(x, keep[1], keep[2])
		z = math.clamp(z, keep[3], keep[4])
	end
	local dx, dz = x - hero.x, z - hero.z
	local l = math.sqrt(dx * dx + dz * dz)
	if l > 0.05 then
		hero.lx, hero.lz = dx / l, dz / l
	end
	hero.x, hero.z = x, z
	hero.y = absY or (heightAt(x, z, 0) + 2.5 + up)
end

-- One seeded fight: rival `id` against the scripted hero for `secs` (30 Hz steps). Returns the track (every 0.1 s: t,
-- the rival's x, y, z and floor under it, the hero's x, y, z, the brain's last choice), the events (travel stages 2 and
-- 3 with their kind and anchor, warns, hits) and the rival. opts: World.rival's, plus start { x, z }, keep (the hero's
-- room), hero0 (the hero's start), heroFn(t, hero, sim, e) (its own script instead)
function World.fight(Config: any, id: string, secs: number, opts: any?): ({ any }, { any }, any, any)
	local o = opts or {}
	local blocks = World.blocks()
	local heightAt = World.heightAt(blocks)
	local sim = EnemySim.new(Config, { heightAt = heightAt })
	local start = o.start or { -37, -130 }
	local e = World.rival(Config, sim, id, start[1], start[2], o)
	local hero = { id = 1, x = -37, y = 2.5, z = -37, alive = true, lx = 0, lz = 1, hp = 1 }
	local heroes = { hero }
	local track, events = {}, {}
	local t = 0
	local nextSample = 0
	while t < secs and e.alive do
		t += 1 / 30
		if o.heroFn then
			o.heroFn(t, hero, sim, e)
		else
			World.heroAt(t, hero, heightAt, o.keep)
		end
		EnemySim.step(sim, t, heroes)
		for _, ev in EnemySim.drainEvents(sim) do
			if (ev.e == e.id and (ev.k == "travel" or ev.k == "warn" or ev.k == "slam")) or ev.k == "hit" then
				ev.at = t
				table.insert(events, ev)
			end
		end
		if o.tick then
			o.tick(t, sim, e, hero)
		end
		if t >= nextSample then
			nextSample += 0.1
			local du = e.duel
			table.insert(track, {
				t = t,
				x = e.x,
				y = e.y,
				z = e.z,
				floor = heightAt(e.x, e.z, e.y),
				hx = hero.x,
				hy = hero.y,
				hz = hero.z,
				hop = du and du.hop and du.hop.use or nil,
				kind = du and du.hop and du.hop.kind or nil,
			})
		end
	end
	return track, events, e, sim
end

return World
