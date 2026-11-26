-- The twentieth polish pass (2026-11-26): the world boss loop end to end: the schedule and its warning, getting there,
-- the arrival, the phases, low-level heroes by a high-level boss, contribution and rewards, the defeat and the escape,
-- a wipe, and its health against the heroes really fighting it (pass 19 found a solo Leviathan took about 5.5
-- minutes: the health was 60,000 + 4,000 a hero near it when it landed, before anyone had got there). #0 is the band:
-- every world boss in the rotation fought in BossSim by 1, 2, 5, 10, 20 and 30 heroes with tests/balance_sim.luau's
-- typical builds at its level lands inside it (BALANCE_REPORT=1 prints the table). The list is notes/Polish Pass.md
-- ("Twentieth pass"); the Studio checks are notes/Tasks.md 2450-2499. Called from tests/run.luau:
--   require("./polish_pass20_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 20" runs just these.
--
-- The band (seconds from the fight starting, BossSim's fight state, to its fall):
-- * solo, a hero at the boss's level: 90 to 150 s (the median boss 105 to 135)
-- * 2 to 30 heroes at its level: 60 to 120 s (the median boss 75 to 110)
-- * every turnout well inside the 480 s it stays (BOSS_LIFE x 1.5 or more to spare)
-- The model (one hero): balance_sim's median single-target damage a second over every path at the level, x UPTIME
-- (moving, aiming, a fast travel's last steps), melee heroes stop while they run from a warning (half the warnings
-- dodged 70 studs), ranged and flying heroes keep hitting; a fifth of the hits on weak points, the objectives first
-- for every third hero (all of them while a guard stands), never into an open umbrella; health from typical gear, a
-- hero at 0 is Downed 20 s and stands up at full.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local BossSim = require("../src/shared/BossSim")
	local BossMath = require("../src/shared/BossMath")
	local Rng = require("../src/shared/Rng")
	local Sim = require("./balance_sim")
	local B = Config.Boss

	local cache: { [string]: string } = {}
	local function src(path: string): string
		if not cache[path] then
			cache[path] = fs.readFile(path)
		end
		return cache[path]
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end
	local BS = "src/server/Services/BossService.luau"

	local TURNOUTS = { 1, 2, 5, 10, 20, 30 }
	local LEVEL = 25 -- the turnout table's level (the solo row is also run at 5, 15 and 40)
	local UPTIME = 0.8
	local SOLO = { 90, 150 }
	local CROWD = { 60, 120 }

	-- the median single-target damage a second over every power path at a level, typical gear and build
	local dpsAt: { [number]: number } = {}
	local healthAt: { [number]: number } = {}
	local function typical(level: number): (number, number)
		if not dpsAt[level] then
			local list, hp = {}, {}
			for _, set in Config.Abilities.sets do
				local hero = Sim.hero(Config, set, level)
				table.insert(list, (Sim.bestDamage(Config, hero, false)))
				table.insert(hp, hero.maxHealth)
			end
			dpsAt[level] = Sim.median(list)
			healthAt[level] = Sim.median(hp)
		end
		return dpsAt[level], healthAt[level]
	end

	-- one fight: n heroes at `level` (a hero's own level may differ: opts.levels[i]), joining at opts.join[i] seconds
	-- into the fight (0 by default). Returns the seconds it took (or nil: it retreated), and the sim.
	local function fight(id: string, n: number, level: number, opts: any?): (number?, any)
		local o = opts or {}
		local def = B.bosses[id]
		local rng = Rng.new(31 + n)
		local start = 0
		for i = 1, n do
			if (o.join and o.join[i] or 0) <= 0 then
				start += BossMath.fighterWeight(Config, (o.levels and o.levels[i]) or level, level)
			end
		end
		start = math.clamp(start, 1, B.hp.crowd.cap)
		local sim =
			BossSim.new(Config, id, 0, 0, 0, BossMath.maxHp(Config, start, level, 0), level, 0, Rng.new(19))
		sim.crowd = start
		sim.prep = 0
		local t, dt = 0, 0.1
		BossSim.step(sim, B.schedule.landing + 0.05, {})
		t = B.schedule.landing + 0.05
		local fightAt = t
		local heroes, st, rows = {}, {}, {}
		for i = 1, n do
			local lvl = (o.levels and o.levels[i]) or level
			local dps, hpMax = typical(lvl)
			local a = (i - 1) / n * math.pi * 2 + 0.4
			local ranged = i % 2 == 0
			local r = if ranged then 110 else 22
			local y = if ranged and i % 4 == 0 then def.height + 20 else 0
			heroes[i] = { id = i, x = math.cos(a) * r, y = y, z = math.sin(a) * r, alive = false }
			st[i] = {
				ax = math.cos(a) * r,
				az = math.sin(a) * r,
				ay = y,
				ranged = ranged,
				hp = hpMax,
				hpMax = hpMax,
				lvl = lvl,
				dps = dps,
				joinAt = fightAt + ((o.join and o.join[i]) or 0),
				downUntil = 0,
				dodgeUntil = 0,
			}
			rows[i] = { level = lvl, last = nil, near = false }
		end
		while t < sim.endsAt + 1 and sim.state == "fight" do
			t += dt
			for i, h in heroes do
				local s = st[i]
				local here = t >= s.joinAt
				h.alive = here and t >= s.downUntil
				rows[i].near = here
				if h.alive and s.hp <= 0 then
					s.hp = s.hpMax
				end
				local dx, dz = 0, 0
				if s.dodge and t < s.dodgeUntil then
					dx, dz = s.dodge[1], s.dodge[2]
				end
				if s.ay == 0 then
					h.x, h.z = sim.x + s.ax + dx, sim.z + s.az + dz
				else
					h.x, h.z = s.ax + dx, s.az + dz
				end
				h.y = s.ay
			end
			BossSim.followCrowd(sim, t, rows)
			BossSim.step(sim, t, heroes)
			for _, ev in BossSim.drain(sim) do
				if ev.k == "warn" then
					for i, h in heroes do
						if h.alive and rng:chance(0.5) then
							local ux, uz = -(h.z - sim.z), h.x - sim.x
							local l = math.sqrt(ux * ux + uz * uz)
							if l < 1e-3 then
								ux, uz, l = 1, 0, 1
							end
							st[i].dodge = { ux / l * 70, uz / l * 70 }
							st[i].dodgeUntil = t + (ev.t or 1) + 0.3
						end
					end
				elseif ev.k == "strike" or ev.k == "tick" then
					for _, hit in ev.hits or {} do
						local s = st[hit[1]]
						s.hp -= BossMath.newHeroHit(Config, hit[2], s.lvl, level, s.hpMax)
						if s.hp <= 0 then
							s.downUntil = t + 20
						end
					end
				end
			end
			if sim.state ~= "fight" then
				break
			end
			local targets = BossSim.targets(sim)
			local body, weak, objs = {}, {}, {}
			for _, tg in targets do
				if tg.objective then
					table.insert(objs, tg.key)
				elseif not tg.covered then
					table.insert(if tg.weak then weak else body, tg.key)
				end
			end
			for i, h in heroes do
				local s = st[i]
				if h.alive and not (not s.ranged and t < s.dodgeUntil) then
					local key
					if #objs > 0 and (i % 3 == 1 or (def.guard and not sim.exposed)) then
						key = objs[1]
					elseif #weak > 0 and rng:chance(0.2) then
						key = weak[rng:int(1, #weak)]
					elseif #body > 0 then
						key = body[rng:int(1, #body)]
					end
					if key then
						BossSim.damage(sim, key, s.dps * UPTIME * dt)
						rows[i].last = t
					end
				end
			end
		end
		if sim.state == "dead" then
			return t - fightAt, sim
		end
		return nil, sim
	end

	local function median(list: { number }): number
		return Sim.median(list)
	end

	local tableCache: any = nil
	local function timeTable(): any
		if tableCache then
			return tableCache
		end
		local out = {}
		for _, id in B.order do
			out[id] = {}
			for _, n in TURNOUTS do
				out[id][n] = fight(id, n, LEVEL) or math.huge
			end
			for _, L in { 5, 15, 40 } do
				out[id]["solo" .. L] = fight(id, 1, L) or math.huge
			end
		end
		tableCache = out
		return out
	end

	if process.env.BALANCE_REPORT then
		test("Polish pass 20: the boss time table (BALANCE_REPORT=1)", function()
			local tab = timeTable()
			local head = "  [Boss times] boss            "
			for _, n in TURNOUTS do
				head ..= string.format("%6s", n .. "h")
			end
			print(head .. "   solo L5 L15 L40")
			for _, id in B.order do
				local line = string.format("  [Boss times] %-16s", id)
				for _, n in TURNOUTS do
					line ..= string.format("%6.0f", tab[id][n])
				end
				line ..= string.format("   %4.0f %4.0f %4.0f", tab[id].solo5, tab[id].solo15, tab[id].solo40)
				print(line)
			end
			for _, L in { 5, 15, 25, 40 } do
				local d, hp = typical(L)
				print(
					string.format(
						"  [Boss times] level %d: typical %.0f damage a second, %.0f health; solo boss hp %d",
						L,
						d,
						hp,
						BossMath.maxHp(Config, 1, L, 0)
					)
				)
			end
		end)
	end

	test("Polish pass 20 #0: every world boss lands in the band at every turnout", function()
		local tab = timeTable()
		local life = B.schedule.lifespan
		for _, n in TURNOUTS do
			local band = if n == 1 then SOLO else CROWD
			local list = {}
			for _, id in B.order do
				local s = tab[id][n]
				table.insert(list, s)
				check(
					s >= band[1] and s <= band[2],
					string.format(
						"%s with %d hero(es) at level %d: %.0f s (band %d-%d)",
						id,
						n,
						LEVEL,
						s,
						band[1],
						band[2]
					)
				)
				check(s * 1.5 <= life, string.format("%s with %d: well inside its %d s", id, n, life))
			end
			local m = median(list)
			local mid = if n == 1 then { 105, 135 } else { 75, 110 }
			check(
				m >= mid[1] and m <= mid[2],
				string.format("the median boss with %d hero(es): %.0f s (%d-%d)", n, m, mid[1], mid[2])
			)
		end
		for _, L in { 5, 15, 40 } do
			for _, id in B.order do
				local s = tab[id]["solo" .. L]
				check(
					s >= SOLO[1] and s <= SOLO[2],
					string.format("%s solo at level %d: %.0f s (band %d-%d)", id, L, s, SOLO[1], SOLO[2])
				)
			end
		end
	end)
end
