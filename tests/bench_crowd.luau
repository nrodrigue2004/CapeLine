-- Crowded city bench (polish pass 6; not in the suite):  lune run tests/bench_crowd.luau [seconds] [heroes]
-- 90 robots (Config.Enemies.caps.perServer, every street kind) and 30 heroes in a 240-stud square at 60 Hz, robots
-- hurt and replaced: ms a step and ground reads a step. Pass 6: about 0.15 ms a step before and after on this scene
-- (ground reads 110 -> 103, the worst step 1.2-1.5 -> 0.9-1.0 ms); a fresh wave of 90 is where it shows (0.23 -> 0.155).
local process = require("@lune/process")

local Config = require("../src/config")
local EnemySim = require("../src/shared/EnemySim")
local Rng = require("../src/shared/Rng")
local SECONDS = tonumber(process.args[1] or "") or 20
local HEROES = tonumber(process.args[2] or "") or 30

local heightCalls = 0
local function heightAt(x: number, z: number): number
	heightCalls += 1
	local gx, gz = (x + 1000) % 60, (z + 1000) % 60
	if gx >= 20 and gz >= 20 then
		return 30
	end
	return 0
end
local rng = Rng.new(7)
local sim = EnemySim.new(Config, {
	heightAt = heightAt,
	water = function()
		return false
	end,
	random = function()
		return Rng.next(rng)
	end,
})
local kinds = {}
for _, k in Config.Enemies.order do
	local c = Config.Enemies[k]
	if not c.sea and not c.boss and not c.travel and not c.miniBoss then
		table.insert(kinds, k)
	end
end
local function spawnOne(kind)
	local x, z = (Rng.int(rng, -2, 1)) * 60 + Rng.next(rng) * 18 + 1, (Rng.next(rng) - 0.5) * 240
	local cfg = Config.Enemies[kind]
	EnemySim.spawn(sim, kind, x, if cfg.ai == "flyer" then 30 else 0, z, 20)
end
local k = 0
while #sim.enemies < Config.Enemies.caps.perServer do
	k += 1
	spawnOne(kinds[(k - 1) % #kinds + 1])
end
local heroes = {}
for i = 1, HEROES do
	local x, z = (Rng.int(rng, -2, 1)) * 60 + Rng.next(rng) * 18 + 1, (Rng.next(rng) - 0.5) * 240
	table.insert(heroes, { id = i, x = x, y = 3, z = z, cx = x, cz = z, alive = true, lx = 0, lz = -1 })
end
local dt = 1 / 60
local t, acc = 0, 0
local total, worst, n = 0, 0, 0
while t < SECONDS do
	t += dt
	for i, h in heroes do
		local a = t * 0.3 + i
		h.x, h.z = h.cx + math.cos(a) * 25, h.cz + math.sin(a) * 25
	end
	local t0 = os.clock()
	EnemySim.step(sim, t, heroes)
	local s = os.clock() - t0
	total += s
	n += 1
	worst = math.max(worst, s)
	acc += dt
	if acc >= 0.1 then
		acc -= 0.1
		for _ = 1, 8 do
			local e = sim.enemies[Rng.int(rng, 1, #sim.enemies)]
			if e then
				local h = heroes[Rng.int(rng, 1, #heroes)]
				EnemySim.damage(sim, e.id, e.maxHealth * 0.05, h.id, h.x, h.z)
			end
		end
		for _, ev in EnemySim.drainEvents(sim) do
			if ev.k == "die" then
				spawnOne(kinds[Rng.int(rng, 1, #kinds)])
			end
		end
	end
end
print(
	string.format(
		"%d robots %d heroes: %.3f ms/step mean, %.3f worst, heightAt %d/step",
		#sim.enemies,
		HEROES,
		total / n * 1000,
		worst * 1000,
		heightCalls // n
	)
)
