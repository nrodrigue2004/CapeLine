-- The boss overhaul (nate 2026-12-25, notes/Duet Overhaul Doc.md 3I): the giant robot's march, its climb, its parts, the
-- cannon, the crawl and the finish from inside; what every other boss gained; the whole game's difficulty curve; and the
-- bot fights that judge each boss (an idle hero, a button masher, one who circles, a decent player).
-- ONLY="Boss overhaul" runs just these; BALANCE_REPORT=1 prints the tables.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local process = require("@lune/process")
	local WorldMap = require("../src/shared/WorldMap")
	local BuildingState = require("../src/shared/BuildingState")
	local TitanMarch = require("../src/shared/TitanMarch")
	local Rng = require("../src/shared/Rng")
	local B = Config.Boss
	local REPORT = process.env.BALANCE_REPORT == "1"
	local world = T.world or WorldMap.build(Config, 202647)

	local function cityMap(): (any, any)
		local book = BuildingState.new(Config.Destruction, world.buildings)
		return TitanMarch.mapOf(Config, world, function(x, z, r)
			return BuildingState.boxesNear(book, x, z, r)
		end, function(x, z)
			return WorldMap.heightAt(world, x, z)
		end),
			book
	end

	test("Boss overhaul: the giant robot's march is made from the map by name, whatever the dice", function()
		local map = cityMap()
		local bt = world.downtown.beacon
		local def = B.bosses.RustjawPrime
		local town = TitanMarch.district(map, def.march.to)
		local seen = {}
		for s = 1, 12 do
			local p = TitanMarch.plan(map, def.march, def.bodyR, bt.x, bt.z, Rng.new(s))
			check(p ~= nil, "seed " .. s .. ": it has a way")
			if not p then
				continue
			end
			seen[p.from] = true
			local a, z = p.points[1], p.points[#p.points]
			if REPORT then
				print(
					string.format(
						"  [march] seed %d: %s -> %s, %d studs, %d points, %d buildings, speed %.1f, plaza %.0f",
						s,
						p.from,
						p.block,
						p.length,
						#p.points,
						p.smashes,
						TitanMarch.speed(def.march, p.length),
						math.sqrt((a[1] - bt.x) ^ 2 + (a[2] - bt.z) ^ 2)
					)
				)
			end
			check(
				math.sqrt((a[1] - bt.x) ^ 2 + (a[2] - bt.z) ^ 2) <= B.schedule.firstNear,
				"near enough for a first boss"
			)
			check(
				z[1] >= town.x0 - 80
					and z[1] <= town.x1 + 80
					and z[2] >= town.z0 - 80
					and z[2] <= town.z1 + 80,
				"it goes to Downtown"
			)
			check(p.block ~= "" and p.block ~= def.march.to, "it reaches a named block: " .. p.block)
			for _, pt in p.points do
				for _, b in map.near(pt[1], pt[2], def.bodyR) do
					local dx = math.max(math.abs(pt[1] - b.x) - b.sx / 2, 0)
					local dz = math.max(math.abs(pt[2] - b.z) - b.sz / 2, 0)
					check(
						not (b.pinned and dx * dx + dz * dz < def.bodyR ^ 2),
						"never through a building that may not break"
					)
				end
				check(not map.wet(pt[1], pt[2]), "never over water")
			end
		end
		local n = 0
		for _ in seen do
			n += 1
		end
		check(n >= 2, "it does not always come the same way (" .. n .. ")")
	end)

	---------------------------------------------------------------------------
	-- The bot fights: who wins against each boss, on the real sim
	---------------------------------------------------------------------------
	local BossSim = require("../src/shared/BossSim")
	local BossMath = require("../src/shared/BossMath")
	local Sim = require("./balance_sim")
	local TT = Config.Titan

	-- what a hero does: up (the share of its time it hits), dodge (the share of the warnings it gets out of), jump (the
	-- waves and low beams it clears), parts (goes for the parts and the openings), dps (0: it only stands there)
	local BOTS = {
		idle = { up = 0, dodge = 0, jump = 0, parts = false },
		masher = { up = 0.95, dodge = 0, jump = 0, parts = false },
		circler = { up = 0.72, dodge = 0.35, jump = 0.15, parts = false },
		decent = { up = 0.8, dodge = 0.75, jump = 0.75, parts = true },
	}
	local function fight(id: string, kinds: { string }, level: number, seed: number?): any
		local def = B.bosses[id]
		local n = #kinds
		local rng = Rng.new((seed or 5) * 131 + n)
		local maxHp = BossMath.maxHp(Config, n, level, 0, id)
		local sim = BossSim.new(Config, id, 0, 0, 0, maxHp, level, 0, Rng.new((seed or 5) + 60))
		sim.crowd, sim.prep = n, 0
		if def.march then
			sim.route = { { 0, 0 }, { 0, 250 }, { 60, 500 }, { 60, 800 } }
			sim.routeAt = 2
			sim.marchSpeed = TitanMarch.speed(def.march, 805)
		end
		sim.finishOn = def.finish ~= nil
		local t = B.schedule.landing + 0.05
		BossSim.step(sim, t, {})
		local t0 = t
		local st, heroes, rows = {}, {}, {}
		for i, k in kinds do
			local dps, hpMax = Sim.typical(Config, level)
			local a = (i - 1) / n * math.pi * 2 + 0.4
			st[i] = {
				bot = BOTS[k],
				kind = k,
				dps = dps,
				hp = hpMax,
				hpMax = hpMax,
				a = a,
				downUntil = 0,
				busy = 0,
				skip = {},
				downs = 0,
			}
			heroes[i] =
				{ id = i, x = math.cos(a) * 24, y = 3, z = math.sin(a) * 24, alive = true, fights = true }
			rows[i] = { level = level, last = nil, near = true }
		end
		local res = { downs = 0, seen = {}, gun = nil, quiet = 0 }
		local lastAct, dt = t, 0.1
		while (sim.state == "fight" or sim.state == "core") and t < sim.endsAt + 5 do
			t += dt
			for i, h in heroes do
				local s = st[i]
				h.alive = t >= s.downUntil
				if h.alive and s.hp <= 0 then
					s.hp = s.hpMax
				end
				if s.kind == "circler" then
					s.a += 20 / 34 * dt
				end
				local r = if s.kind == "circler" then 34 else 24
				if s.kind == "masher" or s.kind == "idle" then
					-- it stands where it stands and only walks after a boss that has left it behind
					local dx, dz = sim.x - h.x, sim.z - h.z
					local d = math.sqrt(dx * dx + dz * dz)
					if d > 40 and h.alive and s.kind == "masher" then
						h.x += dx / d * 20 * dt
						h.z += dz / d * 20 * dt
					end
				else
					h.x, h.z = sim.x + math.cos(s.a) * r, sim.z + math.sin(s.a) * r
				end
				if s.climbUntil then
					h.climb = t < s.climbUntil
					h.grip = s.bot.dodge > 0.5
					h.y = if h.climb then 80 else 3
				end
			end
			BossSim.followCrowd(sim, t, rows)
			BossSim.step(sim, t, heroes)
			for _, ev in BossSim.drain(sim) do
				if ev.k == "warn" or ev.k == "strike" then
					res.quiet = math.max(res.quiet, t - lastAct)
					lastAct = t
				end
				if ev.k == "warn" then
					res.seen[ev.a] = (res.seen[ev.a] or 0) + 1
					for i, h in heroes do
						local s = st[i]
						if
							h.alive
							and rng:chance(if ev.low or ev.shape == "wave" then s.bot.jump else s.bot.dodge)
						then
							s.skip[ev.a] = t + ev.t + 0.4
							if s.kind == "decent" and i % 2 == 1 and not ev.low then
								s.busy = math.max(s.busy, t + math.min(ev.t, 1.2) * 0.6)
							end
						end
					end
				elseif ev.k == "strike" or ev.k == "tick" or ev.k == "shaken" then
					for _, hit in ev.hits or {} do
						local s = st[hit[1]]
						local dodged = s.skip[ev.a] and t <= s.skip[ev.a]
						if ev.wave == true or ev.k == "tick" then
							dodged = rng:chance(if ev.wave == true then s.bot.jump else s.bot.dodge)
						end
						if not dodged and s.hp > 0 then
							s.hp -= hit[2]
							if ev.toss then
								s.hp = math.max(s.hp, 1)
								s.busy = t + ev.toss.time + 1.5
							end
							if s.hp <= 0 then
								s.downUntil = t + 20
								s.downs += 1
								res.downs += 1
								BossSim.knockout(sim, hit[1], level)
							end
						end
					end
				elseif ev.k == "objective" then
					if sim.cfg.objectives.list[ev.idx].id == TT.cannon.part then
						res.gun = TT.cannon.shots
						res.gunAt = t + 3
					end
				elseif ev.k == "core" then
					res.coreAt = t
				end
			end
			if sim.state == "core" then
				for i, h in heroes do
					if h.alive and st[i].bot.up > 0 and t > res.coreAt + 3 and not sim.diver then
						BossSim.dive(sim, i, t)
						res.blowAt = t + TT.finish.rods * TT.finish.perRod * TT.finish.hitGap + 1
					end
				end
				if res.blowAt and t >= res.blowAt then
					BossSim.blow(sim, sim.diver)
				end
				continue
			end
			if sim.state ~= "fight" then
				break
			end
			local body, weak, parts = {}, {}, {}
			for _, tg in BossSim.targets(sim) do
				if tg.objective then
					table.insert(parts, tg)
				elseif not tg.covered then
					table.insert(if tg.weak then weak else body, tg.key)
				end
			end
			for i, h in heroes do
				local s = st[i]
				if h.alive and s.bot.up > 0 and t >= s.busy then
					rows[i].last = t
					local key = if #body > 0 then body[rng:int(1, #body)] else nil
					local open = sim.openUntil ~= nil and t < sim.openUntil
					if s.bot.parts then
						local web = Config.Titan.giants[id]
						if #parts > 0 and (i % 3 == 1 or (def.guard and not sim.exposed)) and not open then
							local ob = sim.objectives[parts[1].objective]
							if web and sim.cfg.objectives.list[ob.idx].at then
								if not (s.climbUntil and t < s.climbUntil) then
									s.climbUntil = t + 14
									s.busy = t + 3 -- hand over hand up to it
								end
								if ob.hp <= ob.maxHp * TT.rip.loose then
									s.busy = t + TT.rip.time
									BossSim.rip(sim, ob.idx, TT.rip.loose, t)
								end
							end
							key = parts[1].key
						elseif def.guard and sim.exposed then
							key = def.guard.key
						elseif #weak > 0 and rng:chance(if open then 0.6 else 0.25) then
							key = weak[rng:int(1, #weak)]
						end
						if res.gun and res.gun > 0 and t >= res.gunAt and i == 1 then
							res.gun -= 1
							res.gunAt = t + TT.cannon.gap
							BossSim.damage(sim, "body", sim.maxHp * TT.cannon.share)
							s.busy = t + TT.cannon.gap
						end
					elseif def.guard and sim.exposed and rng:chance(0.4) then
						key = def.guard.key
					elseif
						#parts > 0
						and (rng:chance(0.3) or (def.guard and not sim.exposed and rng:chance(0.6)))
					then
						key = parts[rng:int(1, #parts)].key
					elseif #weak > 0 and rng:chance(0.12) then
						key = weak[rng:int(1, #weak)]
					end
					if key then
						BossSim.damage(sim, key, s.dps * s.bot.up * dt)
					end
				end
			end
		end
		res.won = sim.state == "dead"
		res.time = t - t0
		res.left = math.max(0, sim.hp / sim.maxHp)
		res.sim = sim
		return res
	end
	local function line(id: string, kinds: { string }, level: number): (string, number, number, number)
		local wins, time, downs, left = 0, 0, 0, 0
		for s = 1, 5 do
			local r = fight(id, kinds, level, s)
			wins += if r.won then 1 else 0
			time += r.time / 5
			downs += r.downs / 5 / #kinds
			left += r.left / 5
		end
		return string.format("%d/5 %3.0fs %.1fd %3.0f%%", wins, time, downs, left * 100), wins, time, left
	end
	local function many(kind: string, n: number): { string }
		return table.create(n, kind)
	end
	if REPORT then
		test("Boss overhaul: the bot fights' table (BALANCE_REPORT=1)", function()
			local ids = table.clone(B.order)
			table.insert(ids, "NullWarFrame")
			print("  won of 5, seconds, downs a hero, boss health left")
			for _, id in ids do
				for _, k in { "masher", "circler", "decent" } do
					print(
						string.format(
							"  [bots] %-16s %-8s L5 %s | L15 %s | L25 %s | L40 %s | x5 %s | x20 %s",
							id,
							k,
							(line(id, { k }, 5)),
							(line(id, { k }, 15)),
							(line(id, { k }, 25)),
							(line(id, { k }, 40)),
							(line(id, many(k, 5), 25)),
							(line(id, many(k, 20), 25))
						)
					)
				end
			end
		end)
	end
end
