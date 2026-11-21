-- The Crane Trooper is fair to melee (nate 2026-11-21 03:28Z: "the flying ones... aren't fun to go against at
-- all and are way too hard to catch", "CRANE TROOPER", "it is so hard to catch them if you are melee").
-- Run by tests/run.luau (ONLY=Fair flyer).

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local EnemySim = require("../src/shared/EnemySim")

	local function world()
		local seed = 11
		return EnemySim.new(Config, {
			heightAt = function()
				return 0
			end,
			random = function()
				seed = (seed * 1103515245 + 12345) % 2147483648
				return seed / 2147483648
			end,
		})
	end

	test("Fair flyer: the Crane Trooper swoops into melee reach after each burst", function()
		local hero = { id = 1, x = 1500, y = 3, z = 1500, alive = true }
		local heroes = { hero }
		local sim = world()
		local e = EnemySim.spawn(sim, "SparkDrone", hero.x + 30, 12, hero.z, 1)
		local id = (e :: any).id
		local closeTime, t = 0, 0
		for i = 1, 300 do
			t = i / 20
			EnemySim.step(sim, t, heroes)
			EnemySim.drainEvents(sim)
			local en = sim.byId[id]
			local dx, dy, dz = en.x - hero.x, en.y - hero.y, en.z - hero.z
			if math.sqrt(dx * dx + dy * dy + dz * dz) <= 9 then
				closeTime += 1 / 20
			end
		end
		check(closeTime >= 2.5, string.format("within 9 studs of a standing hero %.1f s of 15 s", closeTime))
	end)

	test("Fair flyer: a hit staggers it down to the ground, and it never flees", function()
		local hero = { id = 1, x = 1500, y = 3, z = 1500, alive = true }
		local heroes = { hero }
		local sim = world()
		local e = EnemySim.spawn(sim, "SparkDrone", hero.x + 15, 14, hero.z, 1)
		local id = (e :: any).id
		for i = 1, 20 do
			EnemySim.step(sim, i / 20, heroes)
		end
		EnemySim.damage(sim, id, 5, 1, hero.x, hero.z)
		for i = 21, 36 do
			EnemySim.step(sim, i / 20, heroes)
		end
		local en = sim.byId[id]
		check(en.y <= 4, string.format("staggered down to the ground (y %.1f)", en.y))
		check(Config.Enemies.SparkDrone.fleeBelow == 0, "never flees")
		check(Config.Enemies.SparkDrone.hover.max <= 14, "hovers low enough to reach")
	end)
end
