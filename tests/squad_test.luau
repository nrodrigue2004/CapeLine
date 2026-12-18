-- squad_test.luau: the robots' squad brain (Shared.SquadSim, 2026-12-18, nate: "i want our ai to be like real
-- players"): a mixed pack round a moving hero in a block of buildings never idles, never sticks on a wall, spreads
-- round the hero; it turns to a hit from behind and a hurt gunner takes cover the hero can't see; its aim is fair
-- (a hero standing still close up gets hit, one who keeps moving is missed more, and close up it rarely misses).
-- Called from tests/run.luau: require("./squad_test")({ test = test, check = check, Config = Config })
return function(env: any)
	local test, check, Config = env.test, env.check, env.Config
	local EnemySim = require("../src/shared/EnemySim")
	local SquadSim = require("../src/shared/SquadSim")

	-- a block: flat ground and a few buildings (x0, x1, z0, z1, height)
	local BLOCKS = {
		{ -30, -14, -10, 10, 30 },
		{ 14, 30, -6, 14, 30 },
		{ -8, 8, 28, 40, 30 },
		{ -6, 6, -46, -34, 30 },
	}
	local function heightAt(x: number, z: number): number
		for _, b in BLOCKS do
			if x >= b[1] and x <= b[2] and z >= b[3] and z <= b[4] then
				return b[5]
			end
		end
		return 0
	end
	local function newSim(seed: number): any
		local n = seed
		local sim = EnemySim.new(Config, {
			heightAt = function(x, z)
				return heightAt(x, z)
			end,
			random = function()
				n += 1
				return (math.sin(n * 12.9898) * 43758.5453) % 1
			end,
		})
		sim.squadStats = { idle = 0, fighting = 0 }
		return sim
	end

	-- one fight of a mixed pack round a hero walking a loop in the block: idle share, the worst stuck seconds and the
	-- melee robots' closest pair's average angle round the hero
	local function packFight(): (any, number, number, number)
		local sim = newSim(3)
		local kinds =
			{ "BruteBot", "BruteBot", "Swarmer", "Swarmer", "Grappler", "Captain", "Sniper", "MedicUnit" }
		local robots = {}
		for i, k in kinds do
			local a = i / #kinds * math.pi * 2
			local e = EnemySim.spawn(sim, k, math.cos(a) * 70, 3, math.sin(a) * 70, 10) :: any
			check(e ~= nil, "spawns " .. k)
			if e then
				e.target = 1
				table.insert(robots, e)
			end
		end
		local hero = { id = 1, x = 0, y = 3, z = -20, alive = true, lx = 0, lz = -1, hp = 1 }
		local stuck: { [any]: number } = {}
		local worst = 0
		local last: { [any]: { number } } = {}
		local spreadSum, spreadN = 0, 0
		for step = 1, 60 * 70 do
			local t = step / 60
			-- the hero walks a slow loop round the block's middle (a player kiting a pack)
			local a = t * 0.35
			local tx, tz = math.cos(a) * 22, math.sin(a) * 22 - 14
			if heightAt(tx, tz) <= 0.5 then
				hero.x, hero.z = tx, tz
			end
			EnemySim.step(sim, t, { hero })
			EnemySim.drainEvents(sim)
			if step % 60 == 0 then
				for _, e in robots do
					if e.alive then
						local p = last[e]
						local d = math.sqrt((e.x - hero.x) ^ 2 + (e.z - hero.z) ^ 2)
						-- wants to move (far from its hero for its kind) but has gone nowhere in a second
						-- (a gunner holds anywhere inside its own range band, like a player picking a spot to shoot from)
						local band = if e.cfg.keep and e.cfg.keep.max then e.cfg.keep.max else 45
						local far = d > (if SquadSim.RANGED[e.ai] then band else 9)
						if p and far and math.sqrt((e.x - p[1]) ^ 2 + (e.z - p[2]) ^ 2) < 0.6 then
							stuck[e] = (stuck[e] or 0) + 1
							worst = math.max(worst, stuck[e])
							if env.verbose and stuck[e] >= 3 then
								print(
									string.format(
										"    stuck %s (%s) at %.0f,%.0f y %.1f, hero %.0f,%.0f d %.0f st %s wind %s",
										e.kind,
										e.ai,
										e.x,
										e.z,
										e.y,
										hero.x,
										hero.z,
										d,
										tostring(e.state),
										tostring((e.windupUntil or 0) > sim.now)
									)
								)
							end
						else
							stuck[e] = 0
						end
						last[e] = { e.x, e.z }
					end
				end
				-- the melee robots round the hero: the smallest angle between two of them
				if t > 15 then
					local angs = {}
					for _, e in robots do
						if e.alive and not SquadSim.RANGED[e.ai] then
							local d = math.sqrt((e.x - hero.x) ^ 2 + (e.z - hero.z) ^ 2)
							if d < 20 then
								table.insert(angs, math.atan2(e.z - hero.z, e.x - hero.x))
							end
						end
					end
					if #angs >= 3 then
						local best = math.huge
						for i = 1, #angs do
							for j = i + 1, #angs do
								local dd = math.abs((angs[i] - angs[j] + math.pi) % (2 * math.pi) - math.pi)
								best = math.min(best, dd)
							end
						end
						spreadSum += math.deg(best)
						spreadN += 1
					end
				end
			end
		end
		return sim, worst, spreadSum / math.max(spreadN, 1), spreadN
	end

	test(
		"Squad brain: a mixed pack never idles, never sticks on a wall and spreads round its hero",
		function()
			local B = Config.Enemies.brain
			B.on = false
			local _, worstOff, spreadOff = packFight()
			B.on = true
			local sim, worst, spread, spreadN = packFight()
			local S = sim.squadStats
			local idleShare = S.idle / math.max(S.fighting, 1)
			if env.verbose then
				print(
					string.format(
						"  idle %.1f%%, worst stuck %d s (%d without), spread %.0f deg (%.0f without)",
						idleShare * 100,
						worst,
						worstOff,
						spread,
						spreadOff
					)
				)
			end
			check(S.fighting > 100, string.format("the pack fought (%.0f robot-seconds)", S.fighting))
			check(
				idleShare <= 0.12,
				string.format("idle time %.0f%% of the fight (at most 12%%)", idleShare * 100)
			)
			check(
				worst <= 3,
				string.format("stuck time: no robot stood still on a wall over 3 s (worst %d s)", worst)
			)
			check(
				worst <= worstOff,
				string.format("no worse stuck than without the brain (%d s, %d s)", worst, worstOff)
			)
			check(spreadN > 5, "melee robots closed in round the hero")
			check(
				spread >= spreadOff * 1.5,
				string.format(
					"they spread round the hero, not in a queue (closest pair %.0f degrees apart on average, %.0f without)",
					spread,
					spreadOff
				)
			)
		end
	)

	test(
		"Squad brain: a hit from behind turns a robot; a hurt gunner takes cover the hero cannot see",
		function()
			local sim = newSim(5)
			local hero = { id = 1, x = 0, y = 3, z = -20, alive = true, lx = 0, lz = -1, hp = 1 }
			local e = EnemySim.spawn(sim, "BruteBot", 0, 3, 0, 10) :: any
			e.target = 1
			e.yaw = 0 -- facing -z (toward the hero)
			EnemySim.step(sim, 0.1, { hero })
			e.yaw = math.pi -- now facing +z: away from the hero
			sim.now = 0.2
			EnemySim.damage(sim, e.id, 1, 1, hero.x, hero.z)
			local fx, fz = -math.sin(e.yaw), -math.cos(e.yaw)
			local tx, tz = hero.x - e.x, hero.z - e.z
			local l = math.sqrt(tx * tx + tz * tz)
			check((fx * tx + fz * tz) / l > 0.95, "a hit from behind turns it to face its attacker")

			-- a Sniper beside a building, its hero in the open: hurt hard, it gets out of sight
			local sim2 = newSim(7)
			local hero2 = { id = 1, x = -22, y = 3, z = -40, alive = true, lx = 0, lz = -1, hp = 1 }
			local s = EnemySim.spawn(sim2, "Sniper", -22, 3, -14, 10) :: any
			s.target = 1
			EnemySim.step(sim2, 0.1, { hero2 })
			sim2.now = 0.2
			EnemySim.damage(sim2, s.id, s.maxHealth * 0.3, 1, hero2.x, hero2.z)
			local hidden = false
			for step = 1, 60 * 3 do
				EnemySim.step(sim2, 0.2 + step / 60, { hero2 })
				EnemySim.drainEvents(sim2)
				if not EnemySim.lineClear(sim2, hero2.x, hero2.y + 1.5, hero2.z, s.x, s.y + 1, s.z) then
					hidden = true
					break
				end
			end
			check(
				hidden,
				string.format("the hurt Sniper is out of its hero's sight (at %.0f, %.0f)", s.x, s.z)
			)
		end
	)

	test(
		"Squad brain: fair aim: it hits a still hero close up, misses a moving one more, never perfect",
		function()
			-- shots and hits by one Captain on a hero at `range` studs that stands still or strafes
			local function rate(range: number, strafe: boolean, level: number): (number, number)
				local sim = newSim(11)
				local hero = { id = 1, x = 60, y = 3, z = 60 - range, alive = true, lx = 0, lz = -1, hp = 1 }
				local e = EnemySim.spawn(sim, "Captain", 60, 3, 60, level) :: any
				e.target = 1
				local shots, hits = 0, 0
				for step = 1, 60 * 40 do
					local t = step / 60
					if strafe then
						-- a player strafing: 16 studs/s, turning every 1.1 s
						local dir = if math.floor(t / 1.1) % 2 == 0 then 1 else -1
						hero.x = math.clamp(hero.x + dir * 16 / 60, 50, 70)
					end
					EnemySim.step(sim, t, { hero })
					for _, ev in EnemySim.drainEvents(sim) do
						if ev.k == "shot" and ev.e == e.id then
							shots += 1
						elseif ev.k == "hit" and ev.e == e.id then
							hits += 1
						end
					end
					-- the robot stays where it is put, so the range holds
					e.x, e.z = 60, 60
				end
				return shots, hits
			end
			local s1, h1 = rate(10, false, 10)
			local s2, h2 = rate(10, true, 10)
			local s3, h3 = rate(40, true, 10)
			check(s1 >= 8 and s2 >= 8 and s3 >= 8, string.format("it fires (%d, %d, %d shots)", s1, s2, s3))
			local miss1 = 1 - h1 / math.max(s1, 1)
			local miss2 = 1 - h2 / math.max(s2, 1)
			local miss3 = 1 - h3 / math.max(s3, 1)
			if env.verbose then
				print(
					string.format(
						"  missed: still close %.0f%%, strafing close %.0f%%, strafing far %.0f%%",
						miss1 * 100,
						miss2 * 100,
						miss3 * 100
					)
				)
			end
			check(
				miss1 <= 0.15,
				string.format("close range, a still hero: %.0f%% missed (at most 15%%)", miss1 * 100)
			)
			check(
				miss2 <= 0.6,
				string.format(
					"close range, a strafing hero: %.0f%% missed (a player close up rarely whiffs)",
					miss2 * 100
				)
			)
			check(
				miss2 >= 0.05,
				string.format("but moving still beats some shots (%.0f%% missed)", miss2 * 100)
			)
			check(
				miss3 > miss2,
				string.format(
					"far off a strafing hero is harder to hit (%.0f%% missed vs %.0f%% close)",
					miss3 * 100,
					miss2 * 100
				)
			)
			-- a higher level aims better
			local react1 = SquadSim.skill(Config, 1)
			local react40 = SquadSim.skill(Config, 40)
			check(react40 < react1, "a higher level reacts faster")
			check(react40 >= 0.15, "but never instantly")
		end
	)
end
