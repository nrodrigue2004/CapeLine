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
		local sim = BossSim.new(
			Config,
			id,
			0,
			0,
			0,
			BossMath.maxHp(Config, start, level, 0, id),
			level,
			0,
			Rng.new(19)
		)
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
				if here and not h.alive then
					s.downT = (s.downT or 0) + dt
				end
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
		local down = 0
		for _, s in st do
			down += s.downT or 0
		end
		sim.downShare = down / math.max(1, n * (t - fightAt))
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
			for _, L in { 1, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50 } do
				local d, hp = typical(L)
				print(
					string.format(
						"  [Boss times] level %d: typical %.0f damage a second (x%.3f of level 20), %.0f health; solo boss hp %d",
						L,
						d,
						d / typical(20),
						hp,
						BossMath.maxHp(Config, 1, L, 0)
					)
				)
			end
			for _, id in B.order do
				local _, sim = fight(id, 1, LEVEL)
				print(
					string.format(
						"  [Boss times] %-16s solo at %d: Downed %.0f%% of it",
						id,
						LEVEL,
						(sim.downShare or 0) * 100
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
	test("Polish pass 20 #1: who counts toward its health, weighted and smoothed", function()
		local C = B.hp.crowd
		check(BossMath.fighterWeight(Config, 30, 30) == 1, "a hero at its level counts 1")
		check(BossMath.fighterWeight(Config, 6, 35) < 0.5, "a level 6 by a level 35 boss counts a little")
		check(BossMath.fighterWeight(Config, 1, 50) == C.weightMin, "never under weightMin")
		check(BossMath.fighterWeight(Config, 50, 5) == C.weightMax, "never over weightMax")
		local rows = {
			{ level = 25, last = 100, near = true },
			{ level = 25, last = 100 - C.active - 1, near = true }, -- stopped a while ago
			{ level = 25, last = 100, near = false }, -- left for a pocket
			{ level = 25, last = nil, near = true }, -- standing in the plaza, never hit it
		}
		check(BossMath.crowdTarget(Config, rows, 25, 100) == 1, "only the one fighting now counts")
		local many = {}
		for i = 1, 40 do
			many[i] = { level = 25, last = 100, near = true }
		end
		check(BossMath.crowdTarget(Config, many, 25, 100) == C.cap, "at most the cap")
		check(BossMath.crowdTarget(Config, {}, 25, 100) == C.weightMin, "at least weightMin")
		check(BossMath.crowdStep(Config, 1, 10, 1) == 1 + C.rise, "it rises at `rise` a second")
		check(math.abs(BossMath.crowdStep(Config, 10, 1, 1) - (10 - C.fall)) < 1e-9, "and falls at `fall`")
		check(C.fall < C.rise and C.active >= 20, "slow to fall, after a wait")
	end)

	test("Polish pass 20 #2 #3 #4: late joiners add a fair share, leavers never refill it", function()
		local C = B.hp.crowd
		local m1, m2 = BossMath.maxHp(Config, 1, 25, 0), BossMath.maxHp(Config, 2, 25, 0)
		local hp, max = BossMath.rescale(Config, m1 * 0.5, m1, m2)
		check(max == m2 and math.abs(hp / max - 0.5) < 1e-6, "a joiner at half health keeps the share")
		check(hp - m1 * 0.5 <= (m2 - m1) * 0.5 + 1, "and adds half its health")
		hp, max = BossMath.rescale(Config, m2 * (C.growUntil - 0.01), m2, BossMath.maxHp(Config, 9, 25, 0))
		check(max == m2, "the crowd arriving for the last phase adds nothing")
		hp, max = BossMath.rescale(Config, m2 * 0.7, m2, m1)
		check(max == m1 and math.abs(hp / max - 0.7) < 1e-6, "a leaver takes their share with them")
		-- over BossSim: 1 hero starts, 9 join 30 s in, 8 of them leave 30 s later
		local level = 25
		local sim = BossSim.new(Config, "RustjawPrime", 0, 0, 0, m1, level, 0, Rng.new(4))
		sim.crowd, sim.prep = 1, 0
		BossSim.step(sim, B.schedule.landing + 0.05, {})
		local rows = {}
		for i = 1, 10 do
			rows[i] = { level = level, last = nil, near = false }
		end
		local t = B.schedule.landing + 0.05
		local lastShare, lastMax, biggest, rose = 1, sim.maxHp, 0, false
		while t < 120 do
			t += 0.1
			for i, r in rows do
				local here = i == 1 or (t >= 35 and (t < 65 or i == 2))
				r.near = here
				if here then
					r.last = t
				end
			end
			BossSim.followCrowd(sim, t, rows)
			BossSim.damage(sim, "body", 30)
			local share = sim.hp / sim.maxHp
			rose = rose or share > lastShare + 1e-9
			biggest = math.max(biggest, math.abs(sim.maxHp - lastMax) / lastMax)
			lastShare, lastMax = share, sim.maxHp
		end
		check(not rose, "its share never goes up (no refill)")
		check(biggest < 0.2, string.format("no jump in its max (biggest step %.0f%%)", biggest * 100))
		check(sim.crowd ~= nil and sim.crowd < 10, "the crowd fell back after they left")
	end)

	test("Polish pass 20 #5 #6: a late crowd and a crowd that leaves both finish in time", function()
		local join, levels = {}, {}
		for i = 1, 10 do
			join[i] = if i == 1 then 0 else 40
			levels[i] = LEVEL
		end
		local s = fight("LumenMaw", 10, LEVEL, { join = join, levels = levels })
		check(
			s ~= nil and s <= CROWD[2] + 40,
			string.format("one hero, then nine at 40 s: %s s", tostring(s and math.floor(s)))
		)
		local lone = fight("RustjawPrime", 1, LEVEL)
		check(lone ~= nil and s ~= nil and s < lone, "the crowd that came still makes it faster than alone")
	end)

	test(
		"Polish pass 20 #7 #8: a level 6 by a level 35 boss: the 8-level cap holds and it adds a little",
		function()
			check(B.newHero.gap == 8 and B.newHero.maxHit == 0.3, "nate's rule kept")
			local hp = 500
			check(
				BossMath.newHeroHit(Config, 999, 6, 35, hp) == hp * 0.3,
				"one hit at most 30% of its health"
			)
			check(BossMath.newHeroHit(Config, 999, 28, 35, hp) == 999, "7 levels below takes it all")
			local four = BossMath.maxHp(Config, 4, 35, 0)
			local five = BossMath.maxHp(Config, 4 + BossMath.fighterWeight(Config, 6, 35), 35, 0)
			check(
				five - four < (BossMath.maxHp(Config, 5, 35, 0) - four) * 0.5,
				"the new hero adds under half a hero"
			)
			local levels = { 35, 35, 35, 35, 6 }
			local s = fight("RustjawPrime", 5, 35, { levels = levels })
			check(
				s ~= nil and s <= CROWD[2],
				string.format("four 35s and a 6 still finish in the band (%s)", tostring(s))
			)
		end
	)

	test("Polish pass 20 #9: a wiped crowd comes back to the boss it left", function()
		local sim = BossSim.new(Config, "LumenMaw", 0, 0, 0, 100000, 25, 0, Rng.new(2))
		BossSim.step(sim, B.schedule.landing + 0.05, {})
		sim.hp = 50000
		local t = B.schedule.landing + 0.05
		for _ = 1, 200 do
			t += 0.1
			BossSim.step(sim, t, {})
		end
		check(sim.hp == 50000, "no generator heal with nobody fighting it (" .. math.floor(sim.hp) .. ")")
		local h = { id = 1, x = 20, y = 0, z = 0, alive = true }
		for _ = 1, 10 do
			t += 0.1
			BossSim.step(sim, t, { h })
		end
		check(sim.hp > 50000, "they heal it again once someone is back")
	end)

	test("Polish pass 20 #10: the escape waits for a crowd finishing it", function()
		local O = B.schedule.overtime
		check(O and O.below > 0 and O.below <= 0.15 and O.max > 0 and O.max <= 60, "a short overtime")
		local function at(share: number, heroes: { any }, extra: number): string
			local sim = BossSim.new(Config, "RustjawPrime", 0, 0, 0, 100000, 25, 0, Rng.new(3))
			BossSim.step(sim, B.schedule.landing + 0.05, {})
			sim.hp = 100000 * share
			BossSim.step(sim, sim.endsAt + extra, heroes)
			return sim.state
		end
		local h = { { id = 1, x = 30, y = 0, z = 0, alive = true } }
		check(at(0.05, h, 1) == "fight", "a sliver left and a hero on it: it stays")
		check(at(0.05, h, O.max + 1) == "retreat", "but not past the overtime")
		check(at(0.5, h, 1) == "retreat", "half its health left: it leaves on time")
		check(at(0.05, {}, 1) == "retreat", "nobody on it: it leaves on time")
		local war = BossSim.new(Config, "NullWarFrame", 0, 0, 0, 1000, 25, 0, Rng.new(3))
		check(not BossSim.overtime(war, 1e7, 3), "never the mission War-Frame")
		check(
			has(BS, "elseif now >= s.endsAt and SCHED.overtime then s.endsAt + SCHED.overtime.max"),
			"the bar counts it"
		)
	end)

	test("Polish pass 20 #11 #12 #13: tanks, revives and real heals credited", function()
		check(B.contribution.absorbShare > 0 and B.contribution.absorbShare <= 1, "absorbShare tuned")
		check(
			has(BS, "local close = hero.alive and frontline(f, hero)"),
			"a strike checks the frontline first"
		)
		check(has(BS, "absorbed(f, hero, capped, taken or 0)"), "and credits what it did not take")
		check(has(BS, "BossSim.isClose(f.sim,"), "inside the boss's melee reach")
		check(
			has(
				"src/server/Services/DeathService.luau",
				"math.max(hero.health, Config.Boss.contribution.reviveSupport or 0)"
			),
			"a revive counts reviveSupport"
		)
		check(
			has("src/server/Services/HeroService.luau", "return math.max(0, hero.health - before)"),
			"heal says what it gave"
		)
		local CS = "src/server/Services/CombatService.luau"
		local n = 0
		for _ in string.gmatch(src(CS), "Supported:Fire%(hero, healed%)") do
			n += 1
		end
		check(n == 3, "regen, ally heal ticks and healing fields credit the real heal (" .. n .. ")")
		check(has(CS, "Supported:Fire(hero, given)"), "and Soul Harvest")
		-- a healer and a frontline tank who hit it less than the damage dealers still earn a real tier beside them
		local function ledger(absorb: number): any
			return {
				[1] = { damage = 9000, support = 0, objectives = 0 },
				[2] = { damage = 8000, support = 0, objectives = 0 },
				[3] = { damage = 7000, support = 0, objectives = 0 },
				[4] = { damage = 6000, support = 0, objectives = 0 },
				[5] = { damage = 5000, support = 0, objectives = 0 },
				[6] = { damage = 4000, support = 0, objectives = 0 },
				[7] = { damage = 500, support = 4000, objectives = 0 }, -- healer
				[8] = { damage = 3000, support = absorb, objectives = 0 }, -- tank: blocked 3,000 of boss hits
			}
		end
		local without = BossMath.tiers(Config, BossMath.scores(Config, ledger(0)))
		local with =
			BossMath.tiers(Config, BossMath.scores(Config, ledger(3000 * B.contribution.absorbShare)))
		check(with[7] == "mvp", "the healer is an MVP (" .. tostring(with[7]) .. ")")
		check(without[8] == "participant", "a tank's damage alone is a Participant")
		check(
			with[8] == "mvp" or with[8] == "contributor",
			"holding the front makes it a Contributor or better (" .. tostring(with[8]) .. ")"
		)
	end)

	test("Polish pass 20 #14 #15: the warning shows where, and the MAP can take you there", function()
		check(BossMath.alertLead(Config) == 600, "from the 10-minute alert")
		check(
			has(BS, "if left <= BossMath.alertLead(Config) then"),
			"the idle packet names the boss and its site"
		)
		check(has(BS, 'toWorld("BossState", statePacket(now))'), "sent with the alert")
		check(
			has("src/client/Ui/MapScreen.luau", 'local coming = b.state == 0 and type(b.x) == "number"'),
			"the MAP draws the coming boss's diamond"
		)
		check(has("src/client/Ui/MapScreen.luau", '"the world boss", true)'), "and its tap fast travels")
		check(has(BS, "if now >= startAt and anyoneOut() then"), "no landing with every player in a scene")
		check(has(BS, "hero.loaded and hero.scene == nil"), "out in the city")
	end)

	test("Polish pass 20 #16 #17 #18 #19: the boss on screen", function()
		local WF = "src/client/Fx/WorldFx.luau"
		check(has(WF, "BossAnim.rebase(sh.anim, k)"), "a new max is not a hit (flinch)")
		check(has(WF, "sh.chunkAt = if sh.chunkAt then sh.chunkAt * k else nil"), "nor chunks")
		check(has("src/client/Fx/BossAnim.luau", "function BossAnim.rebase("), "BossAnim.rebase")
		local FB = Config.Fx.boss
		check(FB.drawRange >= 800 and FB.drawRange <= 1500, "drawn within drawRange")
		check(has(WF, "if not far then\n\t\tBossTelegraph.warn("), "telegraphs only where they can be seen")
		check(has(WF, "if farFromFight(ev.x, ev.z) then\n\t\treturn"), "strike effects too")
		check(has(WF, "not farFromFight(pivot.Position.X, pivot.Position.Z)"), "and its look sparks")
		for id, def in B.bosses do
			if def.objectives and not def.mission then
				check(
					has("src/client/Ui/WorldHud.luau", def.objectives.kind .. " = "),
					id .. ": its objectives have their own word on the bar"
				)
			end
		end
		for _, id in B.order do
			for _, a in B.bosses[id].attacks do
				check(a.warn >= 1.2, id .. " " .. a.id .. ": its telegraph runs 1.2 s or more")
			end
		end
	end)
end
