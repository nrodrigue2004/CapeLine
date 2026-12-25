-- The interactive fighting pass (nate's Duet Overhaul Doc 3D, 3E and the combat half of 3H, 2026-12-25): limbs, crippled
-- robots, rips, weapon throws, finishers, clashes, juggles, team throws, crowds, growth, ragdolls and getting up.
-- ONLY="Overhaul fight" runs just these. Called from tests/run.luau.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local EnemySim = require("../src/shared/EnemySim")
	local EnemyBuffer = require("../src/shared/EnemyBuffer")
	local LimbRules = require("../src/shared/LimbRules")
	local LimbSim = require("../src/shared/LimbSim")
	local RobotDamage = require("../src/shared/RobotDamage")
	local GetUp = require("../src/shared/GetUp")
	local B = Config.Brawl
	local L = B.limbs

	local function flat(): any
		return EnemySim.new(Config, {
			heightAt = function()
				return 0
			end,
			water = function()
				return false
			end,
		})
	end

	test("Overhaul fight limbs: who can lose one, and what a hit takes", function()
		for _, kind in Config.Enemies.order do
			local cfg = Config.Enemies[kind]
			local can = LimbRules.allowed(cfg)
			if cfg.miniBoss or cfg.fake or cfg.twin or cfg.body.small then
				check(can == 0, kind .. " never loses a limb")
			else
				check(LimbRules.has(can, LimbRules.HEAD), kind .. " can lose its head")
				if cfg.sea or cfg.ai == "sentry" then
					check(not LimbRules.has(can, LimbRules.LEGS), kind .. " has no legs to lose")
				end
			end
		end
		local all = LimbRules.allowed(Config.Enemies.BruteBot)
		local function rate(kind: string, share: number, health: number, elite: boolean?): (number, number)
			local n, big = 0, 0
			for seed = 1, 2000 do
				local got = LimbRules.take(L, all, 0, {
					kind = kind,
					share = share,
					health = health,
					seed = seed,
					elite = elite,
				})
				if got ~= 0 then
					n += 1
					if LimbRules.has(got, LimbRules.LEGS + LimbRules.HEAD) then
						big += 1
					end
				end
			end
			return n / 2000, big
		end
		check(rate("field", 0.5, 0.5) == 0, "a burn never tears")
		check(rate("super", 0.05, 0.5) == 0, "a scratch never tears")
		check(rate("super", 0.5, 0) == 0, "the killing blow bursts it, no limb")
		check(math.abs(rate("heavy", 0.3, 0.5) - L.chance.heavy) < 0.05, "a heavy tears about half the time")
		local _, eliteBig = rate("super", 0.3, 0.9, true)
		check(eliteBig == 0, "a fresh elite keeps its head and legs")
		-- the same roll on every run
		local h = { kind = "heavy", share = 0.3, health = 0.5, seed = 77 }
		check(LimbRules.take(L, all, 0, h) == LimbRules.take(L, all, 0, h), "one seed, one answer")
	end)

	test(
		"Overhaul fight limbs: the wire: 2 bytes a torn robot, none for whole ones, inside the packet's limit",
		function()
			local sim = flat()
			local list = {}
			for i = 1, 80 do
				local e = EnemySim.spawn(sim, "SparkDrone", i, 10, 0, 5)
				if e then
					table.insert(list, e)
				end
			end
			local whole = EnemyBuffer.encodeFor(1, 0, list, 0, 0, 0, 500, 60)
			check(
				buffer.len(whole) == EnemyBuffer.HEADER + 60 * EnemyBuffer.PER,
				"a whole pack costs what it did"
			)
			for i, e in list do
				e.limbs = if i % 2 == 0 then LimbRules.ARM_L else nil
			end
			list[1].limbs = LimbRules.HEAD + LimbRules.LEGS
			local b = EnemyBuffer.encodeFor(2, 0, list, 0, 0, 0, 500, 65)
			check(
				buffer.len(b) <= EnemyBuffer.LIMIT - EnemyBuffer.MARGIN,
				"inside the limit: " .. buffer.len(b)
			)
			local _, _, rows = EnemyBuffer.decode(b)
			check(#rows >= 50, "still " .. #rows .. " robots")
			local map, spare = {}, {}
			EnemyBuffer.decodeInto(b, map, spare)
			for _, row in rows do
				local e = sim.byId[row.id]
				check((row.limbs or 0) == (e.limbs or 0), "robot " .. row.id .. "'s limbs arrive")
				check((map[row.id].limbs or 0) == (e.limbs or 0), "and through decodeInto")
			end
		end
	)

	test(
		"Overhaul fight limbs: a torn robot keeps coming, never harder than a whole one, and always goes down",
		function()
			local function run(kind: string, bits: number, seconds: number): (number, any, any)
				local sim = flat()
				local e = EnemySim.spawn(
					sim,
					kind,
					0,
					if Config.Enemies[kind].ai == "flyer" then 8 else 0,
					0,
					10
				) :: any
				local hero = { id = 1, x = 0, y = 3, z = -12, alive = true, lx = 0, lz = 1 }
				if bits ~= 0 then
					EnemySim.tear(sim, e.id, bits, 1)
				end
				local dmg, t = 0, 0
				while t < seconds do
					t += 1 / 30
					EnemySim.step(sim, t, { hero })
					for _, ev in EnemySim.drainEvents(sim) do
						if ev.k == "hit" then
							dmg += ev.damage
						end
					end
					if not e.alive then
						break
					end
				end
				return dmg / seconds, e, sim
			end
			for _, kind in Config.Enemies.order do
				local cfg = Config.Enemies[kind]
				local can = LimbRules.allowed(cfg)
				if can == 0 or cfg.sea or cfg.disguise then
					continue
				end
				local whole = run(kind, 0, 20)
				for name, bits in
					{
						arm = LimbRules.ARM_R,
						arms = LimbRules.ARMS,
						legs = LimbRules.LEGS,
						head = LimbRules.HEAD,
					}
				do
					if bit32.band(can, bits) ~= bits then
						continue
					end
					local torn = run(kind, bits, 20)
					-- (a Medic whole barely fights and a Sentry is slow to line up: a small flat allowance over a very low number)
					check(
						torn <= math.max(whole * 1.05, 6),
						kind .. " without " .. name .. string.format(": %.1f against %.1f", torn, whole)
					)
				end
				-- it leaks out by itself
				for _, bits in { LimbRules.LEGS, LimbRules.HEAD } do
					if bit32.band(can, bits) == bits then
						local _, e, sim = run(kind, bits, 40)
						check(not e.alive, kind .. " torn " .. bits .. " goes down on its own")
						check(sim.byId[e.id] == nil, "and is gone from the sim")
					end
				end
			end
			-- a crawler moves in on you and grabs
			local sim = flat()
			local e = EnemySim.spawn(sim, "BruteBot", 0, 0, 0, 5) :: any
			EnemySim.tear(sim, e.id, LimbRules.LEGS, 1)
			local hero = { id = 1, x = 0, y = 3, z = -14, alive = true }
			local rooted = false
			for i = 1, 240 do
				EnemySim.step(sim, i / 30, { hero })
				for _, ev in EnemySim.drainEvents(sim) do
					rooted = rooted or (ev.k == "hit" and ev.cc == "root")
				end
			end
			check(e.z < -6, "it dragged itself over (z " .. math.floor(e.z) .. ")")
			check(rooted, "and grabbed an ankle")
			-- a jet flyer without its boots comes down
			sim = flat()
			e = EnemySim.spawn(sim, "SparkDrone", 0, 14, 0, 5) :: any
			EnemySim.tear(sim, e.id, LimbRules.LEGS, 1)
			for i = 1, 60 do
				EnemySim.step(sim, i / 30, { hero })
			end
			check(e.y < 4, "a flyer with no boots is on the street")
			-- a headless robot hits its friends
			sim = flat()
			e = EnemySim.spawn(sim, "BruteBot", 0, 0, 0, 5) :: any
			local o = EnemySim.spawn(sim, "BruteBot", 5, 0, 0, 5) :: any
			EnemySim.tear(sim, e.id, LimbRules.HEAD, 1)
			local hurt = false
			for i = 1, 300 do
				o.x, o.z = e.x + 4, e.z -- kept beside it
				EnemySim.step(sim, i / 30, {})
				hurt = hurt or o.health < o.maxHealth
			end
			check(hurt, "swinging blind it caught the robot next to it")
		end
	)

	test("Overhaul fight limbs: the fake skin peels with every hit", function()
		local n = 18
		check(RobotDamage.peel(1, n, 0.8, 0, 1, 3) == 0, "whole: all on")
		check(RobotDamage.peel(0.95, n, 0.8, 4, 1, 3) == 4, "four light hits, four pieces")
		check(RobotDamage.peel(0.95, n, 0.8, 90, 1, 3) == n - 3, "hits alone never bare the last pieces")
		check(
			RobotDamage.peel(0.05, n, 0.8, 1, 1, 3) == RobotDamage.count(0.05, n, 0.8),
			"health still rules"
		)
	end)

	test(
		"Overhaul fight get up: robots thrown into anything stand back up on a good floor in bounded time",
		function()
			local G = B.ragdoll.getUp
			-- a rough block: a wall, a building to go through, a ledge, a pit, a crater, a canal, a pillar field, a narrow alley
			local function height(x: number, z: number): number
				if x > 40 and x < 80 and math.abs(z) < 30 then
					return 60 -- a building
				elseif x > -60 and x < -40 then
					return 14 -- a ledge (a low roof) to fall off or land on
				elseif math.abs(x + 100) < 8 and math.abs(z) < 8 then
					return -22 -- a shaft with sheer sides
				elseif (x - 0) ^ 2 + (z - 70) ^ 2 < 144 then
					return -10 * (1 - ((x - 0) ^ 2 + (z - 70) ^ 2) / 144) -- a crater
				elseif z < -60 and z > -90 then
					return -12 -- the canal's bed
				elseif z > 110 and (math.floor(x / 5) % 2 == 0) and (math.floor(z / 5) % 2 == 0) then
					return 30 -- pillars five studs apart
				end
				return 0
			end
			local function wet(x: number, y: number, z: number): boolean
				return z < -60 and z > -90 and y < -1
			end
			local spots = {
				{ 30, 0 },
				{ 36, 10 },
				{ 85, 0 },
				{ -38, 0 },
				{ -50, 0 },
				{ -90, 0 },
				{ -100, 12 },
				{ 0, 55 },
				{ 0, 70 },
				{ 10, -55 },
				{ 10, -95 },
				{ 0, 108 },
				{ 12, 118 },
				{ 0, 0 },
			}
			local worst, throws, worstWhy = 0, 0, ""
			for _, kind in { "SneakBot", "BruteBot", "NullSentinel", "BurglarBot" } do
				for _, through in { true, false } do
					for si, s in spots do
						for a = 0, 7 do
							local sim = EnemySim.new(Config, {
								heightAt = height,
								water = wet,
								wallHit = function()
									return through
								end,
							})
							sim.waterTop = -2
							local e = EnemySim.spawn(sim, kind, s[1], 0, s[2], 5) :: any
							e.homeX, e.homeY, e.homeZ = 0, EnemySim.halfHeight(e.cfg), 0
							EnemySim.step(sim, 0.05, {})
							local ang = a / 8 * math.pi * 2 + si
							local plan =
								Config.Combat.knock.kinds[({ "strike", "heavy", "charged", "super" })[a % 4 + 1]]
							EnemySim.launch(
								sim,
								e.id,
								math.cos(ang),
								math.sin(ang),
								plan.dist,
								plan.lift,
								plan.speed,
								1
							)
							throws += 1
							local t, upAt = 0.05, nil
							local rest = nil
							while t < 14 do
								t += 1 / 30
								EnemySim.step(sim, t, {})
								if not e.launch then
									rest = rest or t
									if not bit32.btest(e.flags, 1) and t > e.nextTick - 0.2 then
										upAt = t
										if t - rest > 0.2 then
											break
										end
									end
								else
									rest, upAt = nil, nil
								end
							end
							local half = EnemySim.halfHeight(e.cfg)
							local why = string.format(
								"%s from %d,%d way %d %s: at %.1f %.1f %.1f",
								kind,
								s[1],
								s[2],
								a,
								tostring(through),
								e.x,
								e.y,
								e.z
							)
							check(upAt ~= nil, "it got up: " .. why)
							if (upAt or 99) > worst then
								worst = upAt or 99
								worstWhy = why
							end
							local floor = height(e.x, e.z)
							check(
								math.abs(e.y - half - floor) < 0.6,
								"on its floor (" .. floor .. "): " .. why
							)
							check(
								not wet(e.x, floor + 1, e.z) and not (e.z < -60 and e.z > -90),
								"dry: " .. why
							)
							check(
								GetUp.wayOut(
									G,
									{ heightAt = height },
									e.x,
									e.z,
									floor,
									math.min(e.cfg.radius or 2.5, 2)
								),
								"and it can walk off: " .. why
							)
						end
					end
				end
			end
			check(
				worst < 8,
				string.format("%d throws, the slowest up in %.1f s: %s", throws, worst, worstWhy)
			)
		end
	)
end
