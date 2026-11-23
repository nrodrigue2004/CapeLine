-- Boss fights a hero can always finish (nate 2026-11-23, Everything Left 881-884): the mission robot cap, flyers
-- that come down within reach, bigger boss hit bodies and flight that goes any way at once.
-- Run by tests/run.luau (ONLY=Reach).

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local EnemySim = require("../src/shared/EnemySim")
	local MissionRules = require("../src/shared/MissionRules")
	local MoveMath = require("../src/shared/MoveMath")
	local Status = require("../src/shared/Status")

	local function world()
		local seed = 7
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

	test("Reach: a mission keeps its robots under the cap and waves wait for room (EL 881)", function()
		local cap = Config.Story.waveCap
		check(cap.alive <= 8 and cap.dmg < 1, "a small cap and softer wave hits")
		check(MissionRules.waveRoom(cap, 0, 1, 5) == 5, "an empty run takes a full wave")
		check(MissionRules.waveRoom(cap, cap.alive, 1, 5) == 0, "a full run takes none")
		check(MissionRules.waveRoom(cap, cap.alive - 1, 1, 5) == 0, "less than minRoom left: the wave waits")
		check(MissionRules.waveRoom(cap, cap.alive - 3, 1, 5) == 3, "a wave fills only the room left")
		check(MissionRules.waveRoom(cap, cap.alive, 3, 5) == 4, "more heroes, more room")
		-- a slow hold: a wave every 14 s for 3 minutes never piles up past the cap
		local alive = 0
		local most = 0
		for _ = 1, 13 do
			alive += MissionRules.waveRoom(cap, alive, 1, 5)
			most = math.max(most, alive)
			alive = math.max(0, alive - 1) -- the hero beats only one a wave
		end
		check(most <= cap.alive, string.format("at most %d up at once (was unbounded)", most))
		local src = require("@lune/fs").readFile("src/server/Services/MissionService.luau")
		check(
			string.find(src, "MissionRules.waveRoom(Config.Story.waveCap", 1, true) ~= nil,
			"every squad obeys the cap"
		)
	end)

	test(
		"Reach: a stunned flyer drops to the ground; a high one comes down to a grounded hero (EL 883)",
		function()
			local hero = { id = 1, x = 1500, y = 3, z = 1500, alive = true }
			local heroes = { hero }
			local sim = world()
			local e = EnemySim.spawn(sim, "Radiant", hero.x + 20, 30, hero.z, 5)
			check(e ~= nil, "Radiant spawns")
			local id = (e :: any).id
			local en = sim.byId[id]
			en.y = 30
			Status.apply(en.status, "stun", 3, 0)
			for i = 1, 40 do
				EnemySim.step(sim, i / 20, heroes)
				EnemySim.drainEvents(sim)
			end
			check(
				en.y <= Config.Combat.flyerReach.above + 0.5,
				string.format("dazed, it fell to %.1f (was frozen at 30)", en.y)
			)
			-- hold it high for a while: it comes down beside the hero
			local FR = Config.Combat.flyerReach
			local low = 0
			for i = 41, 400 do
				if i < 60 then
					en.y = 40
				end
				EnemySim.step(sim, i / 20, heroes)
				EnemySim.drainEvents(sim)
				if en.y - 0 <= FR.low + 3 then
					low += 1 / 20
				end
			end
			check(low >= 2, string.format("near the ground %.1f s of 17 s", low))
		end
	)

	test("Reach: mini-bosses and bosses have bigger hit bodies", function()
		local sim = world()
		local r = EnemySim.spawn(sim, "Radiant", 100, 10, 100, 5)
		local d = EnemySim.spawn(sim, "SparkDrone", 140, 10, 100, 5)
		local rr, dr = 0, 0
		for _, c in EnemySim.candidates(sim) do
			if c.id == (r :: any).id then
				rr = c.r
			elseif c.id == (d :: any).id then
				dr = c.r
			end
		end
		check(
			rr >= Config.Enemies.Radiant.radius * Config.Combat.bossHit.mult,
			string.format("Radiant's body %.1f", rr)
		)
		check(dr == (Config.Enemies.SparkDrone.radius or 2.5), "a plain robot keeps its body")
	end)

	test("Reach: boosted flight turns any way at once, no swooping turn (EL 882)", function()
		local M = Config.Move
		local vx, vy, vz = 0, 0, -M.flight.boost
		for _ = 1, 60 do
			vx, vy, vz = MoveMath.flightStep(M, vx, vy, vz, 100, 100, {
				wishX = 1,
				wishY = 0,
				wishZ = 0,
				vertical = 0,
				boost = true,
				omni = true,
				forward = 0,
			}, 1 / 60)
		end
		check(
			vx > M.flight.cruise and math.abs(vz) < 5,
			string.format("a second later it flies sideways (%.0f, %.0f)", vx, vz)
		)
		vx, vy, vz = 0, 0, -M.flight.cruise
		for _ = 1, 60 do
			vx, vy, vz = MoveMath.flightStep(M, vx, vy, vz, 100, 100, {
				wishX = 0,
				wishY = 0,
				wishZ = -1,
				vertical = 0,
				boost = true,
				omni = true,
				forward = 1,
			}, 1 / 60)
		end
		check(
			-vz > M.flight.cruise and math.sqrt(vx * vx + vy * vy + vz * vz) <= M.flight.boost + 1e-6,
			"boost along the look still builds speed inside the cap"
		)
	end)
end
