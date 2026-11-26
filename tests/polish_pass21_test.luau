-- The twenty-first polish pass (2026-11-26): open-world activities scale with who is doing them. Pass 20 made a world
-- boss's health follow the heroes fighting it and found its objectives still broke in a moment in a crowd; this pass
-- does the same for the objectives and audits incidents (IncidentPlan, IncidentService, SiteKit's squads, rings,
-- breakables and pickups), the random events (EventPlan, EventService), contracts, the Sunken Line's rescues and
-- Control rings with 1, 2, 4, 8 and 15 heroes on one activity. #0 is the band over a time and pay model (below);
-- BALANCE_REPORT=1 prints its table before and after. The list is notes/Polish Pass.md ("Twenty-first pass"); the
-- Studio checks are notes/Tasks.md 2500-2549. Called from tests/run.luau:
--   require("./polish_pass21_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 21" runs just these.
--
-- The model (heroes at the site from the start, level 25 unless named): each hero at the median damage a second of
-- the 28 paths' typical builds (tests/balance_sim.luau Sim.typical) x UPTIME; every robot costs RETARGET s of a
-- hero's time to reach (they run, fly and spread); a rescue trip is TRIP s (an event's boats are further:
-- EV_TRIP); a meteor shard GRAB s; a hold runs at Incidents.holdRate; an event's next wave comes on its time or once
-- the last is beaten (after: never sooner than crowd.earlyGap after it came); a world boss objective is hit by a
-- third of the crowd (all of it while the Swarm Queen's guard stands), as in pass 20's fights. "Before" is the same
-- model with this pass's crowd rows taken out.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local IncidentPlan = require("../src/shared/IncidentPlan")
	local EventPlan = require("../src/shared/EventPlan")
	local BossMath = require("../src/shared/BossMath")
	local BossSim = require("../src/shared/BossSim")
	local ControlRules = require("../src/shared/ControlRules")
	local ContractPlan = require("../src/shared/ContractPlan")
	local DeepLayout = require("../src/shared/DeepLayout")
	local Formulas = require("../src/shared/Formulas")
	local Progress = require("../src/shared/Progress")
	local Rng = require("../src/shared/Rng")
	local Sim = require("./balance_sim")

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
	local IS = "src/server/Services/IncidentService.luau"
	local ES = "src/server/Services/EventService.luau"
	local CS = "src/server/Services/ContractService.luau"
	local KS = "src/server/Services/ControlService.luau"
	local US = "src/server/Services/UnderwaterService.luau"
	local SK = "src/server/Services/SiteKit.luau"

	local LEVEL = 25
	local TURNOUTS = { 1, 2, 4, 8, 15 }
	local BOSS_TURNOUTS = { 1, 2, 5, 10, 20, 30 }
	local UPTIME = 0.8
	local RETARGET = 1.0
	local TRIP = 12
	local EV_TRIP = 14
	local GRAB = 8
	local BETWEEN = 15 -- seconds from one incident's clear to the next one's start (the flight, the refill)

	-- "before": the same Config with this pass's crowd rows taken out
	local function before(): any
		local C = table.clone(Config)
		C.Incidents = table.clone(Config.Incidents)
		C.Incidents.crowd = nil
		C.Events = table.clone(Config.Events)
		C.Events.crowd = nil
		C.Boss = table.clone(Config.Boss)
		C.Boss.hp = table.clone(Config.Boss.hp)
		C.Boss.hp.crowd = table.clone(Config.Boss.hp.crowd)
		C.Boss.hp.crowd.objectives = nil
		C.Deep = table.clone(Config.Deep)
		C.Deep.rescues = table.clone(Config.Deep.rescues)
		C.Deep.rescues.crowd = nil
		return C
	end
	local OLD = before()

	local function dps(level: number): number
		return (Sim.typical(Config, level)) * UPTIME
	end
	local function ready(kind: string, level: number): boolean
		return IncidentPlan.kindReady(Config, kind, level)
	end
	local function squadTime(rows: { any }, level: number, n: number): number
		local total, count = 0, 0
		for _, r in rows do
			if Config.Enemies[r.kind] then
				total += Formulas.enemyHealth(Config, r.kind, level) * r.n
				count += r.n
			end
		end
		return total / (n * dps(level)) + count * RETARGET / n
	end

	---------------------------------------------------------------------------
	-- Incidents
	---------------------------------------------------------------------------
	local function incStep(C: any, step: any, level: number, n: number): number
		local IC = C.Incidents
		local k = step.kind
		local d = dps(level)
		if k == "defeat" or k == "nest" then
			local rows = table.clone(step.spawn or {})
			if IC.crowd then
				local base = 0
				for _, r in rows do
					base += r.n
				end
				for _, r in IncidentPlan.crowdRows(rows, IncidentPlan.crowdNeed(IC, base, n) - base) do
					table.insert(rows, r)
				end
			end
			return squadTime(rows, level, n) + (if k == "nest" then 6 else 0)
		elseif k == "leader" then
			return Formulas.enemyHealth(Config, step.leader, level) / (n * d) + 3
		elseif k == "find" then
			return 8 / math.min(n, 3) + squadTime(step.spawn, level, n)
		elseif k == "convoy" or k == "tug" or k == "barrage" then
			return squadTime(step.spawn, level, n) + 4
		elseif k == "rescue" then
			return math.ceil(step.need / n) * TRIP
		elseif k == "hold" then
			return step.need / IncidentPlan.holdRate(IC, n)
		elseif k == "object" then
			local hp = IncidentPlan.objectHp(Config, step.def.hits, level)
			if IC.crowd then
				hp *= IncidentPlan.crowdMult(IC.crowd, n, IC.crowd.objects)
			end
			return hp / (n * d) + 2
		elseif k == "runner" then
			return 15 / math.min(n, 2)
		elseif k == "unmask" then
			return 10 / math.min(n, 2) + 4
		end
		return 5
	end

	-- one template's seconds with n heroes and each hero's Credits (the clear, plus their share of rescue pay)
	local function incident(C: any, tid: string, level: number, n: number): (number, number, number)
		local inc = IncidentPlan.new(
			C.Incidents,
			Rng.new(21 + Config.Incidents.templates[tid].num),
			tid,
			level,
			0,
			{ config = Config }
		)
		local t, rescues = 0, 0
		for i, step in inc.steps do
			t += incStep(C, step, level, n) + (if i > 1 then 4 else 0)
			if step.kind == "rescue" then
				rescues += step.need
			end
		end
		local credits = Progress.earn(Config, "incident", level)
		local each = Progress.earn(Config, "rescue", level)
		credits += each * rescues / n
		return t, credits, C.Incidents.templates[tid].time
	end

	---------------------------------------------------------------------------
	-- Events
	---------------------------------------------------------------------------
	local function waveRows(C: any, row: any, level: number, n: number): { any }
		local r = EventPlan.row(Config, row, level, false, ready)
		if not r then
			return {}
		end
		return { { kind = r.kind, n = EventPlan.crowdN(C.Events, r.n, n) } }
	end
	local function guardRows(C: any, def: any, level: number): { any }
		local out = {}
		for _, row in EventPlan.guardRows(def) do
			for _, r in waveRows(C, row, level, 1) do -- guards come with the event, before the crowd
				table.insert(out, r)
			end
		end
		return out
	end
	local function objHp(C: any, hits: number, level: number, n: number): number
		local hp = IncidentPlan.objectHp(Config, hits, level)
		local c = C.Events.crowd
		if c then
			hp *= 1 + c.objects * (math.clamp(n, 1, c.cap) - 1)
		end
		return hp
	end
	-- seconds with n heroes (nil: not modelled), the count of citizens or shards, and its length
	local function event(C: any, id: string, level: number, n: number): (number?, number?, number)
		local def = C.Events.events[id]
		local d = dps(level)
		local g = def.goal
		local wavesT = 0
		if def.waves then
			local gap = if C.Events.crowd then C.Events.crowd.earlyGap else 0
			for i, w in def.waves do
				local k = squadTime(waveRows(C, w, level, n), level, n)
				wavesT += if i < #def.waves then math.min(def.waveGap, math.max(k, gap)) else k
			end
		end
		if g == "shards" then
			local c = EventPlan.crowdCount(C.Events, def, n)
			return def.fallTime + math.ceil(c / n) * GRAB, c, def.length
		elseif g == "robots" then
			return wavesT, nil, def.length
		elseif g == "rescue" then
			local c = EventPlan.crowdCount(C.Events, def, n)
			return math.ceil(c / n) * EV_TRIP * (if def.waves then 1.25 else 1), c, def.length
		elseif g == "hold" then
			return def.hold / IncidentPlan.holdRate(Config.Incidents, n), nil, def.length
		elseif g == "train" or g == "object" or g == "float" then
			local gt = if def.guards then squadTime(guardRows(C, def, level), level, n) else 0
			return objHp(C, def.hits, level, n) / (n * d) + 3 + gt * 0.5, nil, def.length
		elseif g == "generators" or g == "objects" then
			local sites = def.generators or def.objects
			local groups = math.min(n, sites)
			local per = n / groups
			local site = squadTime(guardRows(C, def, level), level, per)
				+ (
					if g == "generators"
						then def.hold / IncidentPlan.holdRate(Config.Incidents, per)
						else objHp(C, def.hits, level, per) / (per * d)
				)
			return math.ceil(sites / groups) * (site + 8), nil, def.length
		end
		return nil, nil, def.length
	end

	---------------------------------------------------------------------------
	-- World boss objectives (one objective's break time)
	---------------------------------------------------------------------------
	local function objective(C: any, id: string, level: number, n: number): number
		local def = Config.Boss.bosses[id]
		local p = Config.Stats.power
		local base = math.floor(def.objectives.hits * (p.base + p.perLevel * level) + 0.5)
		local hp = BossMath.objectiveHp(C, base, n)
		local hitters = if def.guard then n else math.ceil(n / 3)
		return hp / (hitters * dps(level))
	end

	---------------------------------------------------------------------------
	-- The Sunken Line's commuters a hero swims out a minute (4 commuters, a 40 s trip)
	---------------------------------------------------------------------------
	local function rescuesPerMin(C: any, n: number): number
		local R = C.Deep.rescues
		local wait = if R.crowd then DeepLayout.rescueBack(Config, n) else R.respawn
		local supply = 4 * 60 / math.max(wait, 4 * 40 / math.min(n, 4))
		return math.min(60 / 40, supply / n)
	end

	local function med(list: { number }): number
		return Sim.median(list)
	end

	local function report()
		print(
			"  [Activity] incidents at level 25: median seconds and Credits a hero a minute (all templates)"
		)
		local avail = {}
		for _, tid in Config.Incidents.order do
			if IncidentPlan.available(Config.Incidents, Config, tid, LEVEL) then
				table.insert(avail, tid)
			end
		end
		for _, which in { "before", "after" } do
			local C = if which == "before" then OLD else Config
			local line = string.format("  [Activity] incidents %-6s", which)
			for _, n in TURNOUTS do
				local ts, rate = {}, {}
				for _, tid in avail do
					local t, cr = incident(C, tid, LEVEL, n)
					table.insert(ts, t)
					table.insert(rate, cr / ((t + BETWEEN) / 60))
				end
				line ..= string.format("  %2dh %5.1f s %4.0f/min", n, med(ts), med(rate))
			end
			print(line)
		end
		for _, tid in avail do
			local line = string.format("  [Activity]   %-16s", tid)
			for _, n in TURNOUTS do
				local a = incident(OLD, tid, LEVEL, n)
				local b = incident(Config, tid, LEVEL, n)
				line ..= string.format(" %2dh %4.0f>%4.0f", n, a, b)
			end
			print(line)
		end
		print("  [Activity] events at level 25: seconds before > after (citizens or shards before > after)")
		for _, id in Config.Events.order do
			local line = string.format("  [Activity]   %-18s len %3d", id, Config.Events.events[id].length)
			for _, n in TURNOUTS do
				local a, ca = event(OLD, id, LEVEL, n)
				local b, cb = event(Config, id, LEVEL, n)
				if a and b then
					line ..= string.format(" %2dh %4.0f>%4.0f", n, a, b)
					if ca and cb then
						line ..= string.format("(%d>%d)", ca, cb)
					end
				end
			end
			print(line)
		end
		print("  [Activity] world boss objectives at level 25: seconds to break one, before > after")
		for _, id in Config.Boss.order do
			local line = string.format("  [Activity]   %-16s", id)
			for _, n in BOSS_TURNOUTS do
				line ..= string.format(
					" %2dh %4.1f>%4.1f",
					n,
					objective(OLD, id, LEVEL, n),
					objective(Config, id, LEVEL, n)
				)
			end
			print(line)
		end
		local line = "  [Activity] Sunken Line commuters a hero a minute, before > after:"
		for _, n in TURNOUTS do
			line ..= string.format(" %2dh %.2f>%.2f", n, rescuesPerMin(OLD, n), rescuesPerMin(Config, n))
		end
		print(line)
		local K = Config.Control
		line = "  [Activity] Control ring take from neutral (s):"
		for _, n in TURNOUTS do
			line ..= string.format(" %2dh %.0f", n, K.capture / math.min(K.crowdMax, 1 + K.crowd * (n - 1)))
		end
		print(
			line
				.. string.format(
					"; %d Credits a take to each, %d paid takes an hour",
					K.pay.credits,
					K.pay.perHour
				)
		)
		local owner = ContractPlan.pay(Config, "DroneSweep", LEVEL, 99, false)
		local helper = Progress.earn(Config, "incident", LEVEL)
		print(
			string.format(
				"  [Activity] contract (Drone sweep) at 25: the owner %d Credits, a helper before 0 > after %d (%d an hour at most)",
				owner,
				helper,
				Config.Contracts.helper.perHour
			)
		)
	end

	if process.env.BALANCE_REPORT then
		test("Polish pass 21: the activity time and pay table (BALANCE_REPORT=1)", report)
	end

	test("Polish pass 21 #0: every activity in its band at 1, 2, 4, 8 and 15 heroes", function()
		-- incidents: solo inside 80% of its time at 5, 25 and 40; a crowd's pay a minute within 0.5x to 2.2x a solo
		-- hero's (the median template), and the median crowd clear never under a third of the solo one up to the cap
		for _, L in { 5, 25, 40 } do
			for _, tid in Config.Incidents.order do
				if IncidentPlan.available(Config.Incidents, Config, tid, L) then
					local t, _, limit = incident(Config, tid, L, 1)
					check(
						t <= limit * 0.8,
						string.format("%s solo at %d: %.0f s of its %d", tid, L, t, limit)
					)
				end
			end
		end
		local avail = {}
		for _, tid in Config.Incidents.order do
			if IncidentPlan.available(Config.Incidents, Config, tid, LEVEL) then
				table.insert(avail, tid)
			end
		end
		local function medians(C: any, n: number): (number, number)
			local ts, rate = {}, {}
			for _, tid in avail do
				local t, cr = incident(C, tid, LEVEL, n)
				table.insert(ts, t)
				table.insert(rate, cr / ((t + BETWEEN) / 60))
			end
			return med(ts), med(rate)
		end
		local t1, r1 = medians(Config, 1)
		for _, n in TURNOUTS do
			local t, r = medians(Config, n)
			check(
				r >= r1 * 0.5 and r <= r1 * 2.2,
				string.format("incidents: %d heroes earn %.0f a minute each, solo %.0f (0.5x-2.2x)", n, r, r1)
			)
			if n <= Config.Incidents.crowd.cap then
				check(
					t >= t1 / 3,
					string.format("incidents: %d heroes take %.1f s, solo %.1f (a third or more)", n, t, t1)
				)
			end
		end
		for _, n in TURNOUTS do
			local a = medians(OLD, n)
			local b = medians(Config, n)
			check(
				b >= a and (n == 1 or b > a),
				string.format("incidents with %d: %.1f s, before %.1f", n, b, a)
			)
		end
		-- events: solo inside 85% of its length; every modelled event at 4+ heroes runs at least 10 s, and a crowd
		-- takes three quarters or more of a solo hero's time on waves and big targets (before: a crowd took seconds)
		for _, L in { 5, 25, 40 } do
			for _, id in Config.Events.order do
				local t, _, len = event(Config, id, L, 1)
				if t then
					check(t <= len * 0.85, string.format("%s solo at %d: %.0f s of its %d", id, L, t, len))
				end
			end
		end
		for _, id in Config.Events.order do
			for _, n in TURNOUTS do
				local t, _, len = event(Config, id, LEVEL, n)
				if t then
					check(t <= len * 0.85, string.format("%s with %d: %.0f s of its %d", id, n, t, len))
					if n >= 4 then
						-- (a big target a lone hero breaks in under 13 s: three quarters of that, below)
						local floor = math.min(10, (event(Config, id, LEVEL, 1) :: number) * 0.75)
						check(
							t >= floor,
							string.format("%s with %d: %.0f s (%.0f s or more)", id, n, t, floor)
						)
					end
					local g = Config.Events.events[id].goal
					if g == "robots" or g == "train" or g == "object" or g == "float" then
						local solo = event(Config, id, LEVEL, 1) :: number
						check(
							t >= solo * 0.75,
							string.format("%s with %d: %.0f s, solo %.0f", id, n, t, solo)
						)
					end
				end
			end
		end
		-- world boss objectives: a crowd takes at least 0.6 of a solo hero's time on one (the Swarm Queen's quick
		-- nodes 0.3, as everyone hits them while its guard stands)
		for _, id in Config.Boss.order do
			local solo = objective(Config, id, LEVEL, 1)
			check(solo == objective(OLD, id, LEVEL, 1), id .. ": solo unchanged")
			for _, n in BOSS_TURNOUTS do
				local floor = if Config.Boss.bosses[id].guard then 0.3 else 0.6
				local t = objective(Config, id, LEVEL, n)
				check(
					t >= solo * floor and t <= solo * 2,
					string.format("%s objective with %d: %.1f s, solo %.1f", id, n, t, solo)
				)
			end
		end
		-- the Sunken Line: a hero of up to 4 swims out as many a minute as a solo one; 8 still half
		for _, n in TURNOUTS do
			local r = rescuesPerMin(Config, n)
			check(
				r >= rescuesPerMin(Config, 1) * (if n <= 4 then 0.99 else 0.25),
				"commuters a minute with " .. n
			)
		end
		check(rescuesPerMin(Config, 1) == rescuesPerMin(OLD, 1), "a lone diver unchanged")
	end)

	test("Polish pass 21 #1: boss objectives follow the crowd, solo unchanged, never refilled", function()
		check(BossMath.objectiveHp(Config, 1000, 1) == 1000, "one hero: its health")
		check(BossMath.objectiveHp(Config, 1000, 0.15) == 1000, "under one (a low hero): its health")
		local per = Config.Boss.hp.crowd.objectives
		check(
			BossMath.objectiveHp(Config, 1000, 11) == math.floor(1000 * (1 + per * 10) + 0.5),
			"ten more heroes"
		)
		check(
			BossMath.objectiveHp(Config, 1000, 99)
				== BossMath.objectiveHp(Config, 1000, Config.Boss.hp.crowd.cap),
			"capped"
		)
		local sim = BossSim.new(Config, "RustjawPrime", 0, 0, 0, 100000, LEVEL, 0, Rng.new(3))
		local base = sim.objectives[1].maxHp
		sim.crowd = 10
		BossSim.scaleObjectives(sim)
		check(sim.objectives[1].maxHp == BossMath.objectiveHp(Config, base, 10), "landed for ten")
		sim.objectives[1].hp = sim.objectives[1].maxHp / 2
		sim.crowd = 2
		BossSim.scaleObjectives(sim)
		local ob = sim.objectives[1]
		check(math.abs(ob.hp / ob.maxHp - 0.5) < 1e-6, "a crowd leaving keeps its share (no refill)")
		sim.objectives[2].alive = false
		sim.objectives[2].hp = 0
		sim.crowd = 20
		BossSim.scaleObjectives(sim)
		check(not sim.objectives[2].alive and sim.objectives[2].hp == 0, "a broken one stays broken")
		check(
			sim.objectives[2].maxHp == BossMath.objectiveHp(Config, base, 20),
			"and comes back at the crowd's"
		)
		check(
			has(
				"src/shared/BossSim.luau",
				"BossSim.scaleObjectives(sim) -- (polish pass 21) the crowd it landed for"
			),
			"at the landing"
		)
	end)

	test("Polish pass 21 #2: incident reinforcements and objects follow the heroes at it", function()
		local IC = Config.Incidents
		local C = IC.crowd
		check(IncidentPlan.crowdNeed(IC, 6, 1) == 6, "solo: its squad")
		check(IncidentPlan.crowdNeed(IC, 6, 3) == math.floor(6 * (1 + C.robots * 2) + 0.5), "three heroes")
		check(IncidentPlan.crowdNeed(IC, 20, 6) == 20 + C.maxAdd, "at most maxAdd reinforcements")
		check(IncidentPlan.crowdNeed(IC, 6, 40) == IncidentPlan.crowdNeed(IC, 6, C.cap), "capped")
		local step: any = {
			kind = "defeat",
			need = 6,
			have = 0,
			spawn = { { kind = "BurglarBot", n = 6 } },
			spawned = 6,
		}
		local k = IncidentPlan.reinforce(IC, step, 4, 0)
		check(k == IncidentPlan.crowdNeed(IC, 6, 4) - 6, "four heroes: the gap")
		step.spawned += k
		check(IncidentPlan.reinforce(IC, step, 4, 0) == 0, "sent once")
		check(IncidentPlan.reinforce(IC, step, 2, 0) == 0, "never taken back")
		step.have = step.need * C.upTo
		check(IncidentPlan.reinforce(IC, step, 6, 0) == 0, "none once half done")
		step.have, step.addAt = 0, 5
		check(IncidentPlan.reinforce(IC, step, 6, 1) == 0, "a batch at most every gap")
		local hold: any = { kind = "hold", need = 5, have = 0, spawned = 1 }
		check(IncidentPlan.reinforce(IC, hold, 6, 0) == 0, "only fight steps")
		local rows = IncidentPlan.crowdRows({ { kind = "Turret", n = 1 }, { kind = "BurglarBot", n = 3 } }, 4)
		local sum = 0
		for _, r in rows do
			sum += r.n
		end
		check(sum == 4, "the rows add up")
		local hp, max = IncidentPlan.crowdHp(C, 500, 1000, 1000, 3)
		check(
			max == math.floor(1000 * (1 + C.objects * 2) + 0.5) and math.abs(hp / max - 0.5) < 1e-6,
			"an object keeps its share"
		)
		check(IncidentPlan.crowdStep(C, 1, 5, 0.5) == 5, "the count rises at once")
		check(math.abs(IncidentPlan.crowdStep(C, 5, 1, 1) - (5 - C.fall)) < 1e-9, "and falls slowly")
		check(
			has(IS, "stepCrowd(inc, step, now)") and has(IS, "IncidentPlan.reinforce(IC, step"),
			"the server sends them"
		)
		check(has(IS, "IncidentPlan.crowdHp(C, o.hp, o.maxHp, o.base"), "and scales the object")
	end)

	test("Polish pass 21 #3: healers, shielders and revivers at an incident take part", function()
		check(has(IS, "HeroService.Supported:Connect(function(hero, points)"), "Supported counts")
		check(has(IS, "and next(inc.helpers) ~= nil"), "only at an incident someone is working")
		check(has(IS, "IncidentPlan.sees(inc.side, hero.side)"), "only one they see (and are paid for)")
		check(
			has("src/server/Services/DeathService.luau", "HeroService.Supported:Fire(helper"),
			"a revive fires it"
		)
	end)

	test("Polish pass 21 #4: event waves follow the crowd and never come back to back", function()
		local EC = Config.Events
		check(EventPlan.crowdN(EC, 4, 1) == 4, "solo: the wave")
		check(
			EventPlan.crowdN(EC, 4, 5)
				== math.min(4 + EC.crowd.maxAdd, math.floor(4 * (1 + EC.crowd.robots * 4) + 0.5)),
			"five heroes"
		)
		check(EventPlan.crowdN(EC, 4, 15) <= 4 + EC.crowd.maxAdd, "never past maxAdd more")
		check(EventPlan.crowdN(EC, 4, 99) == EventPlan.crowdN(EC, 4, EC.crowd.cap), "capped")
		check(EventPlan.waveDue(EC, 10, 30, true, 5) == false, "beaten 5 s after it came: not yet")
		check(EventPlan.waveDue(EC, 16, 30, true, 5) == true, "earlyGap after: it comes")
		check(EventPlan.waveDue(EC, 30, 30, false, 5) == true, "on its time")
		check(has(ES, "EventPlan.waveDue(EC, now, ev.nextWave"), "the server waits")
		check(has(ES, "ev.need += r.n - r0.n"), "a robots event's goal grows with its waves")
	end)

	test("Polish pass 21 #5: rescue events are finishable alone and grow with the crowd", function()
		local EC = Config.Events
		for _, id in { "TidalSurge", "HarbourFog" } do
			local def = EC.events[id]
			local solo = EventPlan.crowdCount(EC, def, 1)
			check(solo < def.citizens and solo >= 3, id .. ": fewer citizens alone")
			check(EventPlan.crowdCount(EC, def, 15) == def.citizens, id .. ": its full count for a crowd")
			check(not string.find(def.text, "%d"), id .. ": the text names no count")
		end
		check(
			has(ES, "addCitizen(ev)") and has(ES, "EventPlan.crowdCount(EC, d, ev.peak"),
			"more come as heroes gather"
		)
	end)

	test("Polish pass 21 #6: meteor shards for a crowd, ties shared, an empty hand still rolls", function()
		local EC = Config.Events
		local def = EC.events.MeteorShower
		check(EventPlan.crowdCount(EC, def, 1) == def.shards, "solo: 6")
		check(EventPlan.crowdCount(EC, def, 15) == EC.crowd.shards.max, "a crowd: up to the max")
		local side = EC.events.SparkShipment
		check(
			EventPlan.crowdCount(EC, side, 15) == side.shards and side.shards % 2 == 1,
			"a side event keeps its odd count"
		)
		check(
			has(SK, "if h.tie then") and has(ES, "h.tie = function(hero)"),
			"two heroes on one shard both roll"
		)
		check(has(ES, "or not ev.grabbed[heroId] then"), "a helper with no shard gets the event's roll")
	end)

	test("Polish pass 21 #7: event targets keep their share of a health that follows the crowd", function()
		local EC = Config.Events
		local hp, max = EventPlan.crowdHp(EC, 300, 1000, 1000, 1)
		check(hp == 300 and max == 1000, "solo: unchanged")
		hp, max = EventPlan.crowdHp(EC, 300, 1000, 1000, 4)
		check(
			max == math.floor(1000 * (1 + EC.crowd.objects * 3) + 0.5) and math.abs(hp / max - 0.3) < 1e-6,
			"its share"
		)
		check(
			has(ES, "scale(ev.object)") and has(ES, "scale(g.object)"),
			"the airship, train, float and clamps"
		)
		check(has(ES, "if ev.side then\n\t\treturn\n\tend"), "a side event keeps its own")
	end)

	test("Polish pass 21 #8: a Control take pays who really took part", function()
		local now = 100
		check(ControlRules.credited(Config, { t = 25, last = now }, now), "inside the whole time")
		check(ControlRules.credited(Config, { t = 25, last = now - 3 }, now), "Downed 3 s before the flip")
		check(not ControlRules.credited(Config, { t = 2, last = now }, now), "walked in at the last second")
		check(
			not ControlRules.credited(Config, { t = 25, last = now - Config.Control.pay.recent - 1 }, now),
			"left long before"
		)
		check(
			has(KS, "ControlRules.credited(Config, st, now)") and has(KS, "stays[p.id] = nil"),
			"the server pays them"
		)
		check(Config.Control.pay.perHour == 4, "the hourly cap unchanged")
	end)

	test("Polish pass 21 #9: a contract's helpers get a capped share", function()
		local H = Config.Contracts.helper
		check(ContractPlan.helped(Config, 50, 60, true, 100), "fought beside the owner")
		check(not ContractPlan.helped(Config, nil, 60, true, 100), "never hit its robots")
		check(not ContractPlan.helped(Config, 0, H.recent + 1, true, 100), "long ago")
		check(not ContractPlan.helped(Config, 50, 60, false, 100), "the other side")
		check(not ContractPlan.helped(Config, 50, 60, true, H.radius + 1), "far away")
		local ledger = {}
		for _ = 1, H.perHour do
			check(ContractPlan.helperOk(Config, ledger, 1000), "within the hour's cap")
			table.insert(ledger, 1000)
		end
		check(not ContractPlan.helperOk(Config, ledger, 1000), "the cap")
		check(ContractPlan.helperOk(Config, ledger, 1000 + 3600), "an hour later")
		local owner = ContractPlan.pay(Config, "DroneSweep", LEVEL, 99, false)
		local helper = Progress.earn(Config, "incident", LEVEL)
		check(helper > 0 and helper < owner, "a share, under the owner's pay")
		check(
			has(CS, "payHelpers(player, r)") and has(CS, "EnemyService.Hit:Connect(onHit)"),
			"the server pays it"
		)
		check(
			not has(CS, 'EconomyService.Earned:Fire(hp, "contract")'),
			"not a contract (no daily count or trophy)"
		)
	end)

	test("Polish pass 21 #10: the Sunken Line's commuters wait less with more divers", function()
		local R = Config.Deep.rescues
		check(DeepLayout.rescueBack(Config, 1) == R.respawn, "solo: 240 s")
		check(DeepLayout.rescueBack(Config, 0) == R.respawn, "nobody: 240 s")
		check(DeepLayout.rescueBack(Config, 4) == R.respawn / 4, "four: a quarter")
		check(DeepLayout.rescueBack(Config, 20) == R.respawn / R.crowd, "capped")
		check(
			has(US, "DeepLayout.rescueBack(Config, inLine)") and has(US, "backAt[carry] = now"),
			"the server"
		)
	end)
end
