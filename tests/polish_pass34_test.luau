-- The thirty-fourth polish pass (2026-11-26): how the open-world activities feel and vary minute to minute for a hero
-- playing between missions (incidents, the random events, the Contract Board, the deep's caches and commuters,
-- SiteKit's pieces). #0 walks a hero and a squad of 3 through 30 minutes at levels 5, 20 and 40 on the real rules
-- (tests/openworld_sim.luau) and pins the table: back-to-back repeats, the longest wait, medals, reward a minute by
-- type. The rest are focused checks on each fix: pure rules run in Lune; where only the service can run, the source is
-- read. The list is notes/Polish Pass.md ("Thirty-fourth pass"); the Studio checks are notes/Tasks.md 3150-3199. Called
-- from tests/run.luau:
--   require("./polish_pass34_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 34" runs just these; OPENWORLD_REPORT=1 prints the tables before and after.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local IncidentPlan = require("../src/shared/IncidentPlan")
	local EventPlan = require("../src/shared/EventPlan")
	local ContractPlan = require("../src/shared/ContractPlan")
	local EnemySim = require("../src/shared/EnemySim")
	local Progress = require("../src/shared/Progress")
	local Rng = require("../src/shared/Rng")
	local OW = require("./openworld_sim")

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
	local SV = "src/server/Services/"
	local IS = SV .. "IncidentService.luau"
	local ES = SV .. "EventService.luau"
	local CS = SV .. "ContractService.luau"
	local IC, EC, CC = Config.Incidents, Config.Events, Config.Contracts

	---------------------------------------------------------------------------
	-- #0 the 30-minute table
	---------------------------------------------------------------------------
	local POLICIES = { "incidents", "contracts", "mixed" }
	local SEEDS = { 1, 2, 3, 4 }
	-- every level x turnout x policy over 4 seeds (downtown and the outskirts in turn): totals and pay by type
	local function table34(old: boolean): any
		local out = {}
		for _, L in OW.LEVELS do
			for _, n in { 1, 3 } do
				local a = {
					inc = 0,
					rep = 0,
					near = 0,
					con = 0,
					conRep = 0,
					same = 0,
					ev = 0,
					evGoal = 0,
					longest = 0,
					medals = { gold = 0, silver = 0, bronze = 0 },
					pay = {},
				}
				for _, pol in POLICIES do
					for _, seed in SEEDS do
						local r = OW.run(Config, {
							level = L,
							n = n,
							policy = pol,
							seed = seed,
							old = old,
							area = if seed % 2 == 0 then "outskirts" else "downtown",
						})
						a.inc += r.incidents
						a.rep += r.incRepeats
						a.near += r.incNear
						a.con += r.contracts
						a.conRep += r.conRepeats
						a.same += r.sameSites
						a.ev += #r.events
						a.evGoal += r.evGoalRepeats
						a.longest = math.max(a.longest, r.longest)
						for k, v in r.medals do
							a.medals[k] += v
						end
						for k, p in r.pay do
							local q = a.pay[k] or { credits = 0, renown = 0, time = 0 }
							a.pay[k] = q
							q.credits += p.credits
							q.renown += p.renown
							q.time += p.time
						end
					end
				end
				for _, q in a.pay do
					q.cpm = q.credits / math.max(q.time, 1) * 60
					q.rpm = q.renown / math.max(q.time, 1) * 60
				end
				out[L .. ":" .. n] = a
			end
		end
		return out
	end

	local function report(before: any, after: any)
		print(
			"  [OpenWorld34] 30 minutes between missions, 4 seeds x 3 policies (incidents, contracts, mixed), before > after"
		)
		print(
			"  [OpenWorld34] lvl heroes | incidents: back to back / within 3 | contracts: back to back, same sites | events: same goal | longest wait s"
		)
		for _, L in OW.LEVELS do
			for _, n in { 1, 3 } do
				local b, a = before[L .. ":" .. n], after[L .. ":" .. n]
				print(
					string.format(
						"  [OpenWorld34] L%-2d %dh | %3d/%3d > %3d/%3d of %3d | %2d, %2d > %2d, %2d of %2d | %d > %d of %d | %3.0f > %3.0f",
						L,
						n,
						b.rep,
						b.near,
						a.rep,
						a.near,
						a.inc,
						b.conRep,
						b.same,
						a.conRep,
						a.same,
						a.con,
						b.evGoal,
						a.evGoal,
						a.ev,
						b.longest,
						a.longest
					)
				)
			end
		end
		print(
			"  [OpenWorld34] Credits and Renown a hero a minute by type (time on it, its travel in), before > after"
		)
		for _, L in OW.LEVELS do
			for _, n in { 1, 3 } do
				local b, a = before[L .. ":" .. n], after[L .. ":" .. n]
				local line = string.format("  [OpenWorld34] L%-2d %dh", L, n)
				for _, k in { "incident", "event", "contract" } do
					local pb, pa = b.pay[k], a.pay[k]
					if pb and pa then
						line ..= string.format(
							" | %s %3.0f>%3.0f Cr %3.0f>%3.0f R",
							k,
							pb.cpm,
							pa.cpm,
							pb.rpm,
							pa.rpm
						)
					end
				end
				print(line)
			end
		end
		print("  [OpenWorld34] incident medals (gold/silver/bronze), before > after")
		for _, L in OW.LEVELS do
			for _, n in { 1, 3 } do
				local b, a = before[L .. ":" .. n].medals, after[L .. ":" .. n].medals
				print(
					string.format(
						"  [OpenWorld34] L%-2d %dh %3d/%2d/%2d > %3d/%2d/%2d",
						L,
						n,
						b.gold,
						b.silver,
						b.bronze,
						a.gold,
						a.silver,
						a.bronze
					)
				)
			end
		end
		for _, L in OW.LEVELS do
			local d = OW.deep(Config, L)
			print(
				string.format(
					"  [OpenWorld34] the deep at L%d: caches %.0f Cr %.0f R a minute (%d each), commuters %.0f Cr %.0f R; the whole set %.1f min, then %d min of cooldown",
					L,
					d.cache.credits,
					d.cache.renown,
					d.cache.each,
					d.commuter.credits,
					d.commuter.renown,
					d.burst,
					d.cooldown
				)
			)
		end
	end

	test(
		"Polish pass 34 #0: 30 minutes of open-world play: variety, waits, medals and pay by type",
		function()
			local before, after = table34(true), table34(false)
			if process.env.OPENWORLD_REPORT == "1" then
				report(before, after)
			end
			local repBefore, repAfter, incs, sameBefore = 0, 0, 0, 0
			for key, a in after do
				local b = before[key]
				repBefore += b.rep
				repAfter += a.rep
				incs += a.inc
				sameBefore += b.same
				check(a.same == 0, key .. ": no contract offered again with the same sites")
				check(a.evGoal == 0, key .. ": no two events with the same goal back to back")
				check(a.longest <= 45, key .. ": the longest wait between activities is short: " .. a.longest)
				-- every type pays, and none is clearly the only one worth doing
				for _, k in { "incident", "event", "contract" } do
					local p = a.pay[k]
					check(
						p ~= nil and p.cpm > 0 and p.rpm > 0,
						key .. ": " .. k .. " pays Credits and Renown"
					)
				end
				local hi, lo = 0, math.huge
				for _, k in { "incident", "event", "contract" } do
					hi = math.max(hi, a.pay[k].rpm)
					lo = math.min(lo, a.pay[k].rpm)
				end
				check(
					hi <= 3 * lo,
					string.format("%s: Renown a minute within 3x by type (%.0f to %.0f)", key, lo, hi)
				)
				check(a.medals.gold < a.inc * 0.9, key .. ": gold is earned, not given")
				check(a.medals.gold > 0, key .. ": gold is reachable")
			end
			check(repBefore > 0, "before: a template came straight back " .. repBefore .. " times")
			check(repAfter <= incs * 0.01, "after: back to back repeats " .. repAfter .. " of " .. incs)
			check(sameBefore > 0, "before: the board offered the same contract with the same sites again")
		end
	)

	---------------------------------------------------------------------------
	-- #1 a hero's next incident leaves out their recent templates and the ones they have up
	---------------------------------------------------------------------------
	test(
		"Polish pass 34 #1: the incident pick leaves out a hero's last templates and the ones up now",
		function()
			local valid = OW.AREAS.downtown
			-- a string last keeps the old draws exactly
			for seed = 1, 20 do
				local a = IncidentPlan.pick(
					IC,
					Rng.new(seed),
					"hero",
					valid,
					"RobotHeist",
					false,
					false,
					nil,
					Config,
					20
				)
				local b = IncidentPlan.pick(
					IC,
					Rng.new(seed),
					"hero",
					valid,
					{ "RobotHeist" },
					false,
					false,
					nil,
					Config,
					20
				)
				check(a == b and a ~= "RobotHeist", "one name or a list of one picks the same")
			end
			local recent = {}
			for _, tid in { "RobotHeist", "TowerFire", "RunawayTram", "FallingSign", "RooftopChase" } do
				IncidentPlan.remember(IC, recent, tid)
			end
			check(#recent == IC.spawner.recent, "remember keeps spawner.recent")
			local avoid = IncidentPlan.avoidFor(IC, recent, { "WaterMain" })
			check(
				avoid[#avoid] == "RooftopChase" and table.find(avoid, "WaterMain") ~= nil,
				"the latest last, the up ones in"
			)
			for seed = 1, 60 do
				local tid =
					IncidentPlan.pick(IC, Rng.new(seed), "hero", valid, avoid, false, false, nil, Config, 20)
				check(
					tid ~= nil and table.find(avoid, tid) == nil,
					"never one of the avoid list: " .. tostring(tid)
				)
			end
			-- only recent ones open: the oldest is given up first, the latest never
			local tiny = { street = true }
			local list = IncidentPlan.choices(IC, "hero", tiny, false, Config, 1)
			local all = table.clone(list)
			local got = IncidentPlan.pick(IC, Rng.new(3), "hero", tiny, all, false, false, nil, Config, 1)
			check(got ~= nil and got ~= all[#all], "every choice recent: still a pick, never the latest")
			check(#all < 2 or got == all[1], "the oldest is the one given up: " .. tostring(got))
			check(
				has(IS, "IncidentPlan.avoidFor(IC, hm.recent, activeOf(hero.id, pos))"),
				"IncidentService passes the list"
			)
			check(has(IS, "IncidentPlan.remember(IC, hm.recent, tid)"), "and remembers each spawn")
		end
	)

	---------------------------------------------------------------------------
	-- #2 events: none of the last 3 and not the last one's goal
	---------------------------------------------------------------------------
	test(
		"Polish pass 34 #2: the event scheduler varies: none of the last 3, never the same goal twice",
		function()
			local st = EventPlan.new(EC, 0)
			local rng = Rng.new(9)
			local t, seen = 0, {}
			while #seen < 40 do
				t += 1
				local id = EventPlan.due(EC, st, t, rng)
				if id then
					table.insert(seen, id)
					EventPlan.finish(st, id)
				end
			end
			for i = 2, #seen do
				check(EC.events[seen[i]].goal ~= EC.events[seen[i - 1]].goal, "a new goal: " .. seen[i])
				for j = math.max(1, i - EC.scheduler.recent), i - 1 do
					check(seen[j] ~= seen[i], "not one of the last " .. EC.scheduler.recent)
				end
			end
			-- with nothing else free the pool stays as it was
			local s2 = EventPlan.new(EC, 0)
			s2.recent = { "MeteorShower" }
			s2.last = "MeteorShower"
			local p = EventPlan.fresh(EC, s2, { "MeteorShower" })
			check(#p == 1, "a pool of one is kept")
		end
	)

	---------------------------------------------------------------------------
	-- #3 event pay through Economy.scale
	---------------------------------------------------------------------------
	test("Polish pass 34 #3: an event pays through Economy.scale like every other earn", function()
		local sc = Config.Economy.scale
		local r = EC.reward
		local c, rn = EventPlan.pay(Config, 20, 1)
		check(c == math.floor((r.credits[1] + r.credits[2] * 20) * sc.credits + 0.5), "Credits x scale")
		check(rn == math.floor((r.renown[1] + r.renown[2] * 20) * sc.renown + 0.5), "Renown x scale")
		local ic, ir = Progress.earn(Config, "incident", 20)
		check(
			rn >= 2 * ir and rn <= 5 * ir,
			string.format("an event's Renown is 2-5 incidents (%d vs %d)", rn, ir)
		)
		check(has(ES, "EventPlan.pay(Config, ev.level, m)"), "EventService pays through it")
		local _ = ic
	end)

	---------------------------------------------------------------------------
	-- #4 the contract radar points at every kind's goal
	---------------------------------------------------------------------------
	test("Polish pass 34 #4: every contract kind has a radar goal", function()
		local kinds = {}
		for id in CC.types do
			kinds[ContractPlan.kind(CC, id)] = true
		end
		local text = src(CS)
		local i = string.find(text, "local function radar", 1, true) :: number
		local j = string.find(text, "local function clock", i, true) :: number
		local body = string.sub(text, i, j)
		for k in kinds do
			check(string.find(body, '"' .. k .. '"', 1, true) ~= nil, "the radar knows " .. k)
		end
		check(
			string.find(body, "SiteKit.safehouses", 1, true) ~= nil,
			"carrying a Rescue run's citizen: a safehouse"
		)
	end)

	---------------------------------------------------------------------------
	-- #5 the incident tracker's bar moves inside a step
	---------------------------------------------------------------------------
	test("Polish pass 34 #5: an incident's bar moves as a breakable or a lone goal robot is hurt", function()
		local inc =
			IncidentPlan.new(IC, Rng.new(1), "CaptainWarband", 20, 0, { config = Config, side = "hero" })
		check(IncidentPlan.fraction(inc) == 0, "0 before")
		local step = IncidentPlan.current(inc) :: any
		check(
			math.abs(IncidentPlan.fraction(inc, IncidentPlan.within(step, 0.4)) - 0.6) < 1e-6,
			"60% at 40% health"
		)
		check(IncidentPlan.fraction(inc, 1) < 1, "never full before it is")
		check(IncidentPlan.within({ kind = "unmask" }, 0.75, 0.5) == 0.5, "the unmask step ends at the crack")
		check(
			IncidentPlan.within({ kind = "defeat", def = { keep = true } }, 0.25, 0.5) == 0.5,
			"the scrap step runs from the crack to 0"
		)
		check(has(IS, "IncidentPlan.fraction(inc.plan, stepPart(inc, step))"), "the wire row sends it")
	end)

	---------------------------------------------------------------------------
	-- #6 the event counter moves on a one-target goal
	---------------------------------------------------------------------------
	test("Polish pass 34 #6: a one-target event's counter is a percentage of its health", function()
		local h, n = EventPlan.shown(0, 1, 0.43)
		check(h == 43 and n == 100, "43 / 100")
		h, n = EventPlan.shown(3, 8, 0.5)
		check(h == 3 and n == 8, "a counted goal as it is")
		h, n = EventPlan.shown(0, 1, 1)
		check(h == 99, "never 100 before it breaks")
		check(has(ES, "EventPlan.shown(ev.have, ev.need, partOf(ev))"), "the packet sends it")
	end)

	---------------------------------------------------------------------------
	-- #7 the marker follows the step's goal
	---------------------------------------------------------------------------
	test(
		"Polish pass 34 #7: an incident's marker follows its runner, convoy, towed car and step spot",
		function()
			check(has(IS, "local function goalPos(inc: Live, step: IncidentPlan.Step?): Vector3"), "goalPos")
			check(has(IS, "math.floor(at.X / 2) * 2,"), "the row carries the spot")
			check(
				has(
					"src/client/Controllers/WorldClient.luau",
					"inc.pos = Vector3.new(r[9], r[10] or inc.pos.Y, r[11])"
				),
				"the device moves the marker"
			)
		end
	)

	---------------------------------------------------------------------------
	-- #8 a lost incident or event has a cue; a quiet replace has none
	---------------------------------------------------------------------------
	test("Polish pass 34 #8: a lost incident or event gives a cue; a quiet replace goes at once", function()
		local juice = {}
		for _, row in Config.Audio.juice do
			juice[row.id] = true
		end
		for _, k in { "incidentLost", "eventLost" } do
			local b = IC.beats[k]
			check(b ~= nil and b.text ~= "" and juice[b.juice], k .. " is a beat with a real juice row")
		end
		check(has(IS, 'beat("incidentLost", inc.stepPos or inc.pos, inc.side)'), "the incident's lost beat")
		check(has(IS, "finish(inc, false, now, true)"), "the abandon is quiet")
		check(has(IS, "elseif inc.quiet then STATE.gone"), "and goes as GONE")
		check(has(ES, 'beat = "eventLost"'), "the event's lost beat")
	end)

	---------------------------------------------------------------------------
	-- #9 a lone site Mimic hides until found
	---------------------------------------------------------------------------
	test("Polish pass 34 #9: the Mimic in the crowd hides until a hero walks up or waits it out", function()
		local dg = Config.Enemies.Mimic.disguise
		local function run(sim: any, heroes: { any }, from: number, to: number): number
			local t = from
			while t < to do
				t += 0.05
				EnemySim.step(sim, t, heroes)
				EnemySim.drainEvents(sim)
			end
			return t
		end
		local sim = EnemySim.new(Config, {
			heightAt = function()
				return 0
			end,
		})
		local m = EnemySim.spawn(sim, "Mimic", 0, 0, 0, 10) :: any
		m.tag = 5
		-- a flyer over the crowd, out of its reveal reach
		local hero = { id = 1, x = 0, y = dg.reveal + 10, z = 0, alive = true }
		local t = run(sim, { hero }, 0, 1)
		check(m.disguised, "alone from the start: it hides (it showed itself on its first tick)")
		t = run(sim, { hero }, t, t + dg.lone + 2)
		check(not m.disguised, "a hero near it " .. dg.lone .. " s: it shows itself, so the step can end")
		-- walking up to it finds it at once
		local s2 = EnemySim.new(Config, {
			heightAt = function()
				return 0
			end,
		})
		local m2 = EnemySim.spawn(s2, "Mimic", 0, 0, 0, 10) :: any
		m2.tag = 6
		run(s2, { { id = 1, x = 4, y = 3, z = 0, alive = true } }, 0, 1)
		check(not m2.disguised, "a hero walking up to it finds it")
	end)

	---------------------------------------------------------------------------
	-- #10 the board re-rolls after a finish
	---------------------------------------------------------------------------
	test(
		"Polish pass 34 #10: the Contract Board re-rolls after each finish and leaves the last types off",
		function()
			local a = ContractPlan.offers(CC, 7, "hero", 100, 20, false, nil, Config)
			local b = ContractPlan.offers(CC, 7, "hero", 100, 20, false, nil, Config, { round = 0 })
			for i, o in a do
				check(o.type == b[i].type and o.seed == b[i].seed, "round 0 is the window's own board")
			end
			local c = ContractPlan.offers(
				CC,
				7,
				"hero",
				100,
				20,
				false,
				nil,
				Config,
				{ round = 1, avoid = { a[1].type } }
			)
			for _, o in c do
				check(o.type ~= a[1].type, "the type just finished is left off")
				for _, p in a do
					check(o.seed ~= p.seed, "new seeds: new sites")
				end
			end
			check(#c == CC.board.offers, "a full board")
			check(
				has(
					CS,
					"{ round = if profile then profile.daily.contractsDone else 0, avoid = finished[player] }"
				),
				"the service"
			)
		end
	)

	---------------------------------------------------------------------------
	-- #11 squadmates beside a contract's owner get the helper share
	---------------------------------------------------------------------------
	test("Polish pass 34 #11: squadmates near a contract's owner are paid the helper share", function()
		check(has(CS, "IncidentService.share(squad, at)"), "the squad hook adds mates near the owner")
		-- (polish pass 42) still capped: a squadmate's shares by helper.squadPerHour in their own ledger
		check(has(CS, "ContractPlan.helperOk(Config, ledger, now, mate)"), "still capped by helper.perHour")
	end)

	---------------------------------------------------------------------------
	-- #12 the other side never moves an incident or a contract
	---------------------------------------------------------------------------
	test(
		"Polish pass 34 #12: only heroes who see it chase the runner, spot the convoy, block shells or drive a truck",
		function()
			check(has(IS, "IncidentPlan.holders(inc.side, SiteKit.heroesIn(here, 120))"), "the runner")
			check(has(IS, "IncidentPlan.holders(inc.side, SiteKit.heroesIn(at, 120))"), "the convoy")
			check(
				has(IS, "IncidentPlan.holders(inc.side, SiteKit.heroesIn(at, row.cover + 3))"),
				"the barrage"
			)
			check(has(IS, '"shellBlocked", at, inc.side)'), "its beat to its own side")
			check(has(CS, "local near = #mine(r.truckPos, def.near) > 0"), "the escort truck")
			check(has(CS, "local holding = #mine(r.gen, def.radius + 3) > 0"), "the generator")
		end
	)

	---------------------------------------------------------------------------
	-- #14 a squad flying together is not handed the same template twice
	---------------------------------------------------------------------------
	test(
		"Polish pass 34 #14: the pick leaves out the templates up round the hero, whoever owns them",
		function()
			check(
				has(IS, "IncidentPlan.avoidFor(IC, hm.recent, activeOf(hero.id, pos))"),
				"the spawn passes its place"
			)
			check(
				has(IS, "(inc.owner == heroId or (inc.pos - pos).Magnitude <= S.radius)"),
				"another hero's incident within the spawner radius counts"
			)
			-- with a squadmate's two templates up, the pick never doubles them while others stay
			local up = { "RobotHeist", "TowerFire", "RunawayTram", "FallingSign" }
			for seed = 1, 40 do
				local tid = IncidentPlan.pick(
					IC,
					Rng.new(seed),
					"hero",
					OW.AREAS.downtown,
					IncidentPlan.avoidFor(IC, {}, up),
					false,
					false,
					nil,
					Config,
					20
				)
				check(tid ~= nil and table.find(up, tid) == nil, "seed " .. seed .. ": " .. tostring(tid))
			end
		end
	)

	---------------------------------------------------------------------------
	-- #13 medals on a par
	---------------------------------------------------------------------------
	test("Polish pass 34 #13: every incident has a par; gold is a quick clear, not any clear", function()
		local P = IC.medal.par
		check(P ~= nil and P.gold < P.silver, "par shares")
		for tid, t in IC.templates do
			check(
				t.par ~= nil and t.par > 0 and t.par * P.silver <= t.time * IC.medal.silver,
				tid .. ": a par inside its limit"
			)
			local side = if t.side == "villain" then "villain" else "hero"
			local inc = IncidentPlan.new(IC, Rng.new(1), tid, 20, 0, { config = Config, side = side })
			check(IncidentPlan.medal(IC, inc, t.par) == "gold", tid .. ": par is gold")
			check(
				IncidentPlan.medal(IC, inc, t.par * (P.gold + P.silver) / 2) == "silver",
				tid .. ": then silver"
			)
			check(IncidentPlan.medal(IC, inc, t.par * P.silver + 1) == "bronze", tid .. ": then bronze")
			-- a clean solo clear (the open-world model's) is gold at every level the template comes up
			for _, L in OW.LEVELS do
				local r = OW.incident(Config, tid, L, 1, side, 3)
				local m = IncidentPlan.medal(IC, { tid = tid, started = 0, deadline = r.limit } :: any, r.t)
				check(
					m == "gold",
					string.format("%s L%d: a clean %.0f s solo clear is gold (%s)", tid, L, r.t, m)
				)
			end
		end
	end)
end
