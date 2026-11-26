-- The twenty-second polish pass (2026-11-26): open-world activities last long enough to be fun at every level and
-- turnout. Pass 21 made incidents, events and boss objectives follow the crowd and left four things: breakable
-- targets' health grew with Power (30 + 6 x L) while a typical hero's damage grows 14 times from level 5 to 40;
-- steps that end on one robot (leader, find, tug, runner, the fake) ended in a second for a crowd; rescue
-- incidents did not grow with a crowd; the rare Double Trouble twin melted in a crowd. #0 is the band over the same
-- time model as pass 21 (below) at levels 5, 15, 25 and 40; BALANCE_REPORT=1 prints its tables before and after.
-- The list is notes/Polish Pass.md ("Twenty-second pass"); the Studio checks are notes/Tasks.md 2550-2599. Called
-- from tests/run.luau:
--   require("./polish_pass22_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 22" runs just these.
--
-- The model (pass 21's): each hero at the median damage a second of the 28 paths' typical builds
-- (tests/balance_sim.luau Sim.typical) x UPTIME; every robot costs RETARGET s of a hero's time to reach; a rescue
-- trip is TRIP s; finding a hidden robot FIND s (split over up to 3 heroes), catching a runner CHASE s (over up to
-- 2) plus half its bolt; a fake is found in FAKE s. "Before" is the same model with this pass's rows taken out
-- (pass 21's crowd rows kept).

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local IncidentPlan = require("../src/shared/IncidentPlan")
	local EventPlan = require("../src/shared/EventPlan")
	local BossMath = require("../src/shared/BossMath")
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
	local NS = "src/server/Services/EnemyService.luau"

	local LEVELS = { 5, 15, 25, 40 }
	local TURNOUTS = { 1, 2, 4, 6, 15 }
	local UPTIME = 0.8
	local RETARGET = 1.0
	local TRIP = 12
	local FIND = 8
	local CHASE = 15
	local FAKE = 10
	local BETWEEN = 15

	-- "before": the same Config with this pass's rows taken out
	local function before(): any
		local C = table.clone(Config)
		C.Incidents = table.clone(Config.Incidents)
		C.Incidents.targets = nil
		-- (polish pass 23) pass 22's robot multiplier (Incidents.squads, IncidentPlan.squadMult) is now every robot's
		-- one level curve (Formulas.robotScale, Config.Enemies.scale.curve): "before" takes the curve out
		C.Enemies = table.clone(Config.Enemies)
		C.Enemies.scale = table.clone(Config.Enemies.scale)
		C.Enemies.scale.curve = nil
		C.Incidents.single = nil
		C.Incidents.crowd = table.clone(Config.Incidents.crowd)
		C.Incidents.crowd.single = nil
		C.Incidents.crowd.citizens = nil
		C.Events = table.clone(Config.Events)
		C.Events.targets = nil
		C.Events.crowd = table.clone(Config.Events.crowd)
		C.Events.crowd.twin = nil
		C.Contracts = table.clone(Config.Contracts)
		C.Contracts.targets = nil
		return C
	end
	local OLD = before()

	local function dps(level: number): number
		return (Sim.typical(Config, level)) * UPTIME
	end
	-- a robot's health at an incident, event or contract (C: with or without the level curve)
	local function robotHp(C: any, kind: string, level: number): number
		return Formulas.enemyHealth(C, kind, level) -- (polish pass 23: the curve is in Formulas.robotScale)
	end
	local function squadTime(C: any, rows: { any }, level: number, n: number, each: number?): number
		local total, count = 0, 0
		for _, r in rows do
			if Config.Enemies[r.kind] then
				total += robotHp(C, r.kind, level) * r.n * (each or 1)
				count += r.n
			end
		end
		return total / (n * dps(level)) + count * RETARGET / n
	end
	-- a lone goal robot's health multiplier for `kind` with n heroes (its solo share x the crowd's)
	local function lone(C: any, kind: string, n: number): number
		local IC = C.Incidents
		local m = IncidentPlan.singleMult(IC, kind)
		if IC.crowd.single then
			m *= IncidentPlan.crowdMult(IC.crowd, n, IC.crowd.single)
		end
		return m
	end
	local function crowdObj(C: any, n: number): number
		return IncidentPlan.crowdMult(C.Incidents.crowd, n, C.Incidents.crowd.objects)
	end

	---------------------------------------------------------------------------
	-- Incidents
	---------------------------------------------------------------------------
	local function fakeHp(C: any, row: any, level: number): number
		local suit = Config.Incidents.dress[row.dress[1]].suit
		return robotHp(C, suit, level) * (row.hpMult or 1)
	end
	local function incStep(C: any, step: any, level: number, n: number, prev: any?): number
		local IC = C.Incidents
		local k = step.kind
		local d = dps(level)
		if k == "defeat" and step.def.keep then
			-- the fake the unmask step cracked: the rest of its health
			local row = prev and prev.def
			return if row then fakeHp(C, row, level) * 0.5 * lone(C, "unmask", n) / (n * d) else 0
		elseif k == "defeat" or k == "nest" then
			local rows = table.clone(step.spawn or {})
			local base = 0
			for _, r in rows do
				base += r.n
			end
			for _, r in IncidentPlan.crowdRows(rows, IncidentPlan.crowdNeed(IC, base, n) - base) do
				table.insert(rows, r)
			end
			return squadTime(C, rows, level, n) + (if k == "nest" then 6 else 0)
		elseif k == "leader" then
			return robotHp(C, step.leader, level) * lone(C, "leader", n) / (n * d) + 3
		elseif k == "find" then
			return FIND / math.min(n, 3) + squadTime(C, step.spawn, level, n, lone(C, "find", n))
		elseif k == "tug" then
			return squadTime(C, step.spawn, level, n, lone(C, "tug", n)) + 4
		elseif k == "convoy" then
			return squadTime(C, step.spawn, level, n, lone(C, "convoy", n)) + 4
		elseif k == "barrage" then
			-- every Bomber down, or the blocks on the shells' clock
			local row = step.def
			return math.min(
				row.blocks * row.every,
				squadTime(C, step.spawn, level, n, lone(C, "barrage", n)) + 4
			)
		elseif k == "rescue" then
			return math.ceil(IncidentPlan.crowdCitizens(IC, step.need, n) / n) * TRIP
		elseif k == "hold" then
			return step.need / IncidentPlan.holdRate(IC, n)
		elseif k == "object" then
			local hp = IncidentPlan.targetHp(Config, IC, step.def.hits, level) * crowdObj(C, n)
			return hp / (n * d) + 2
		elseif k == "runner" then
			local lead = IC.single and IC.single.runner and IC.single.runner.lead or 0
			return CHASE / math.min(n, 2)
				+ lead / 2
				+ robotHp(C, step.def.enemy, level) * lone(C, "runner", n) / (n * d)
		elseif k == "unmask" then
			return FAKE / math.min(n, 2) + fakeHp(C, step.def, level) * 0.5 * lone(C, "unmask", n) / (n * d)
		end
		return 5
	end

	local function plan(C: any, tid: string, level: number): any
		return IncidentPlan.new(
			C.Incidents,
			Rng.new(22 + Config.Incidents.templates[tid].num),
			tid,
			level,
			0,
			{ config = Config, side = "hero" }
		)
	end
	-- one template's seconds with n heroes, each hero's Credits and its time limit
	local function incident(C: any, tid: string, level: number, n: number): (number, number, number)
		local inc = plan(C, tid, level)
		local t, rescues = 0, 0
		for i, step in inc.steps do
			t += incStep(C, step, level, n, inc.steps[i - 1]) + (if i > 1 then 4 else 0)
			if step.kind == "rescue" then
				rescues += IncidentPlan.crowdCitizens(C.Incidents, step.need, n)
			end
		end
		local credits = Progress.earn(Config, "incident", level)
			+ Progress.earn(Config, "rescue", level) * rescues / n
		return t, credits, C.Incidents.templates[tid].time
	end
	local function avail(level: number): { string }
		local out = {}
		for _, tid in Config.Incidents.order do
			if IncidentPlan.available(Config.Incidents, Config, tid, level) then
				table.insert(out, tid)
			end
		end
		return out
	end
	-- every step of `kinds` in the templates open at a level: { tid, i, step, prev }
	local function stepsOf(level: number, kinds: { [string]: boolean }): { any }
		local out = {}
		for _, tid in avail(level) do
			local inc = plan(Config, tid, level)
			for i, s in inc.steps do
				local k = if s.kind == "defeat" and s.def.keep then "keep" else s.kind
				if kinds[k] then
					table.insert(out, { tid = tid, i = i, step = s, prev = inc.steps[i - 1], kind = k })
				end
			end
		end
		return out
	end

	---------------------------------------------------------------------------
	-- Event targets (one hero's time on the target; the waves come on their own)
	---------------------------------------------------------------------------
	local BIG = { AirshipDrop = true, TrainHijack = true, ParadeGoneWrong = true, DataTruck = true }
	local function evTargetHp(C: any, id: string, level: number, n: number): number
		local EC = C.Events
		local def = EC.events[id]
		local hp = IncidentPlan.targetHp(Config, EC, def.hits, level)
		if not def.side then
			hp *= 1 + EC.crowd.objects * (math.clamp(n, 1, EC.crowd.cap) - 1)
		end
		return hp
	end
	local function evTarget(C: any, id: string, level: number, n: number): number
		return evTargetHp(C, id, level, n) / (n * dps(level)) + 3
	end
	-- a moving target's run before it is stopped: ARRIVE s at full speed (the float crawls while nobody is near),
	-- then slowing with its health to its floor
	local ARRIVE = 15
	local function travelled(def: any, t: number): number
		local slow = if def.goal == "train" then 0.3 else 0.3
		local approach = if def.goal == "float" then def.speed * 0.3 else def.speed
		return approach * ARRIVE + def.speed * (1 + slow) / 2 * t
	end
	local function runOf(def: any): number
		if def.goal == "train" then
			return def.speed * def.length * 0.9
		end
		return def.legs * def.leg
	end
	local function clamp(C: any, level: number, n: number): number
		local EC = C.Events
		local def = EC.events.PowerPlantOverload
		local hp = IncidentPlan.targetHp(Config, EC, def.hits, level)
			* (1 + EC.crowd.objects * (math.clamp(n, 1, EC.crowd.cap) - 1))
		return hp / (n * dps(level))
	end
	local function pylon(C: any, level: number): number
		return IncidentPlan.targetHp(Config, C.Contracts, Config.Contracts.types.Demolition.hits, level)
			/ dps(level)
	end

	---------------------------------------------------------------------------
	-- The Double Trouble twin (its hero's level, helpers at its level)
	---------------------------------------------------------------------------
	local function twin(C: any, level: number, n: number): number
		local EC = C.Events
		local hp = robotHp(C, "EvilTwin", level) * EC.events.YourDouble.hpMult
		if EC.crowd.twin then
			hp *= 1 + EC.crowd.twin * (math.clamp(n, 1, EC.crowd.cap) - 1)
		end
		return hp / (n * dps(level))
	end

	local med = Sim.median
	local SINGLE = {
		leader = true,
		find = true,
		tug = true,
		runner = true,
		convoy = true,
		barrage = true,
		unmask = true,
		keep = true,
	}

	local function report()
		print("  [Activity22] typical damage a second (x0.8 uptime) and the robots' level multiplier")
		for _, L in LEVELS do
			print(
				string.format(
					"  [Activity22]   level %2d: %5.0f a second, robots x%.2f (Burglar Bot %.2f s > %.2f s)",
					L,
					dps(L),
					Formulas.robotScale(Config, L) / Formulas.robotScale(OLD, L),
					robotHp(OLD, "BurglarBot", L) / dps(L),
					robotHp(Config, "BurglarBot", L) / dps(L)
				)
			)
		end
		print("  [Activity22] incident breakables alone, seconds before > after")
		for _, s in stepsOf(25, { object = true }) do
			local line = string.format(
				"  [Activity22]   %-14s %-6s %2d hits",
				s.tid,
				s.step.def.label,
				s.step.def.hits
			)
			for _, L in LEVELS do
				line ..= string.format(
					" L%d %4.1f>%4.1f",
					L,
					incStep(OLD, s.step, L, 1),
					incStep(Config, s.step, L, 1)
				)
			end
			print(line)
		end
		print("  [Activity22] event targets alone, seconds before > after (a clamp, a contract pylon)")
		for id in BIG do
			local line = string.format("  [Activity22]   %-16s", id)
			for _, L in LEVELS do
				line ..= string.format(
					" L%d %4.1f>%4.1f",
					L,
					evTarget(OLD, id, L, 1),
					evTarget(Config, id, L, 1)
				)
			end
			print(line)
		end
		local line = "  [Activity22]   clamp           "
		for _, L in LEVELS do
			line ..= string.format(" L%d %4.1f>%4.1f", L, clamp(OLD, L, 1), clamp(Config, L, 1))
		end
		print(line)
		line = "  [Activity22]   contract pylon  "
		for _, L in LEVELS do
			line ..= string.format(" L%d %4.1f>%4.1f", L, pylon(OLD, L), pylon(Config, L))
		end
		print(line)
		print("  [Activity22] lone-robot steps at level 25, seconds before > after (h: heroes)")
		for _, s in stepsOf(25, SINGLE) do
			local l = string.format("  [Activity22]   %-14s %-7s", s.tid, s.kind)
			for _, n in TURNOUTS do
				l ..= string.format(
					" %2dh %4.1f>%4.1f",
					n,
					incStep(OLD, s.step, 25, n, s.prev),
					incStep(Config, s.step, 25, n, s.prev)
				)
			end
			print(l)
		end
		print("  [Activity22] rescue incidents at level 25: people before > after, seconds before > after")
		for _, s in stepsOf(25, { rescue = true }) do
			local l = string.format("  [Activity22]   %-16s", s.tid)
			for _, n in TURNOUTS do
				l ..= string.format(
					" %2dh %d>%d %3.0f>%3.0f",
					n,
					IncidentPlan.crowdCitizens(OLD.Incidents, s.step.need, n),
					IncidentPlan.crowdCitizens(Config.Incidents, s.step.need, n),
					incStep(OLD, s.step, 25, n),
					incStep(Config, s.step, 25, n)
				)
			end
			print(l)
		end
		print("  [Activity22] Double Trouble twin, seconds before > after")
		for _, L in LEVELS do
			local l = string.format("  [Activity22]   level %2d", L)
			for _, n in TURNOUTS do
				l ..= string.format(" %2dh %4.1f>%4.1f", n, twin(OLD, L, n), twin(Config, L, n))
			end
			print(l)
		end
		print("  [Activity22] incidents, median template seconds and Credits a hero a minute, before > after")
		for _, L in LEVELS do
			local l = string.format("  [Activity22]   level %2d", L)
			for _, n in TURNOUTS do
				local ta, tb, ra, rb = {}, {}, {}, {}
				for _, tid in avail(L) do
					local a, ca = incident(OLD, tid, L, n)
					local b, cb = incident(Config, tid, L, n)
					table.insert(ta, a)
					table.insert(tb, b)
					table.insert(ra, ca / ((a + BETWEEN) / 60))
					table.insert(rb, cb / ((b + BETWEEN) / 60))
				end
				l ..= string.format(" %2dh %4.1f>%4.1f s %3.0f>%3.0f", n, med(ta), med(tb), med(ra), med(rb))
			end
			print(l)
		end
	end

	if process.env.BALANCE_REPORT then
		test("Polish pass 22: the activity time table (BALANCE_REPORT=1)", report)
	end

	test("Polish pass 22 #0: every activity in its band at levels 5, 15, 25 and 40", function()
		for _, L in LEVELS do
			-- incident breakables: 8-20 s alone; a crowd (up to the incident cap) never under 5 s
			for _, s in stepsOf(L, { object = true }) do
				local t = incStep(Config, s.step, L, 1)
				check(
					t >= 8 and t <= 20,
					string.format("%s %s alone at %d: %.1f s (8-20)", s.tid, s.step.def.label, L, t)
				)
				for _, n in TURNOUTS do
					local tn = incStep(Config, s.step, L, math.min(n, Config.Incidents.crowd.cap))
					check(
						tn >= 5,
						string.format("%s %s with %d at %d: %.1f s (5+)", s.tid, s.step.def.label, n, L, tn)
					)
				end
				if s.step.def.moving then
					-- the tram stops before the gap: it rolls ARRIVE s, then slows as it takes damage
					local def = { speed = s.step.def.moving, goal = "tram" }
					local run = 7 * ARRIVE + def.speed * (1 + 0.35) / 2 * t
					check(
						run <= 420 * 0.85,
						string.format("%s at %d stops after %.0f of 420 studs", s.tid, L, run)
					)
				end
			end
			-- the big event targets 30-60 s alone; a clamp 8-20 s; a contract pylon 6-15 s
			for id in BIG do
				local def = Config.Events.events[id]
				local t = evTarget(Config, id, L, 1)
				check(t >= 30 and t <= 60, string.format("%s alone at %d: %.1f s (30-60)", id, L, t))
				check(
					t <= def.length * 0.6,
					string.format("%s alone at %d: inside its %d s", id, L, def.length)
				)
				if def.goal == "train" or def.goal == "float" then
					local run = travelled(def, t)
					check(
						run <= runOf(def) * 0.9,
						string.format("%s at %d stopped after %.0f of %.0f studs", id, L, run, runOf(def))
					)
				end
				for _, n in TURNOUTS do
					if not def.side then
						check(
							evTarget(Config, id, L, n) >= t * 0.75,
							string.format("%s with %d at %d: a crowd takes about as long", id, n, L)
						)
					end
				end
			end
			local c = clamp(Config, L, 1)
			check(c >= 8 and c <= 20, string.format("a clamp alone at %d: %.1f s (8-20)", L, c))
			local p = pylon(Config, L)
			check(p >= 6 and p <= 15, string.format("a contract pylon alone at %d: %.1f s (6-15)", L, p))
			-- robots at incidents and events take about as long to beat from 15 up (before: 0.36 at 40)
			for _, kind in { "BurglarBot", "BruteBot", "SparkDrone", "Captain", "Grappler" } do
				local r = (robotHp(Config, kind, L) / dps(L)) / (robotHp(Config, kind, 15) / dps(15))
				if L >= 15 then
					check(
						r >= 0.8 and r <= 1.25,
						string.format("%s at %d: %.2f of level 15's time", kind, L, r)
					)
				end
			end
			-- lone-robot steps: 6-30 s alone, never under 5 s for 2 to 6 heroes (before: about a second)
			for _, s in stepsOf(L, SINGLE) do
				local solo = incStep(Config, s.step, L, 1, s.prev)
				local lo = if s.kind == "keep" then 2 else 6
				check(
					solo >= lo and solo <= 30,
					string.format("%s %s alone at %d: %.1f s (%d-30)", s.tid, s.kind, L, solo, lo)
				)
				for _, n in TURNOUTS do
					if n > 1 and n <= Config.Incidents.crowd.cap then
						local t = incStep(Config, s.step, L, n, s.prev)
						check(
							t >= (if s.kind == "keep" then 1.5 else 5),
							string.format("%s %s with %d at %d: %.1f s", s.tid, s.kind, n, L, t)
						)
					end
				end
			end
			-- every template solo inside 80% of its time; with a crowd inside 90%
			for _, tid in avail(L) do
				for _, n in TURNOUTS do
					local t, _, limit = incident(Config, tid, L, n)
					check(
						t <= limit * (if n == 1 then 0.8 else 0.9),
						string.format("%s with %d at %d: %.0f s of its %d", tid, n, L, t, limit)
					)
				end
			end
			-- the twin: 15-90 s alone, a crowd three quarters or more of that (before: a fifteenth)
			local tw = twin(Config, math.max(L, Config.Events.events.YourDouble.minLevel), 1)
			check(tw >= 15 and tw <= 90, string.format("the twin alone at %d: %.0f s (15-90)", L, tw))
			for _, n in TURNOUTS do
				local t = twin(Config, math.max(L, 6), n)
				check(
					t >= tw * 0.75,
					string.format("the twin with %d at %d: %.0f s, alone %.0f", n, L, t, tw)
				)
			end
		end
		-- rescue incidents: a crowd each has someone to carry (up to the extra people), a lone hero's unchanged
		for _, s in stepsOf(25, { rescue = true }) do
			local base = s.step.need
			check(IncidentPlan.crowdCitizens(Config.Incidents, base, 1) == base, s.tid .. ": alone unchanged")
			for _, n in TURNOUTS do
				local c = IncidentPlan.crowdCitizens(Config.Incidents, base, n)
				if base >= 2 then
					check(
						c >= math.min(n, base + Config.Incidents.crowd.citizens.maxAdd),
						string.format("%s with %d: %d people", s.tid, n, c)
					)
				else
					check(c == 1, s.tid .. ": one person stays one")
				end
			end
		end
		-- the median incident: a crowd's pay a minute within 0.5x-2.2x a solo hero's (pass 21's band)
		for _, L in LEVELS do
			local function medians(n: number): (number, number)
				local ts, rate = {}, {}
				for _, tid in avail(L) do
					local t, cr = incident(Config, tid, L, n)
					table.insert(ts, t)
					table.insert(rate, cr / ((t + BETWEEN) / 60))
				end
				return med(ts), med(rate)
			end
			local _, r1 = medians(1)
			for _, n in TURNOUTS do
				local _, r = medians(n)
				check(
					r >= r1 * 0.5 and r <= r1 * 2.2,
					string.format("incidents at %d: %d heroes earn %.0f a minute, solo %.0f", L, n, r, r1)
				)
			end
		end
	end)

	test("Polish pass 22 #1: breakables on the level curve", function()
		local IC = Config.Incidents
		local t = IC.targets
		local p = Config.Stats.power
		local at20 = IncidentPlan.targetHp(Config, IC, 10, 20)
		check(
			at20 == math.floor(10 * t.mult * (p.base + p.perLevel * t.atLevel) + 0.5),
			"level 20: hits x mult x Power"
		)
		check(
			IncidentPlan.targetHp(Config, OLD.Incidents, 10, 10) == IncidentPlan.objectHp(Config, 10, 10),
			"no targets row: the old objectHp"
		)
		local a, b = IncidentPlan.targetHp(Config, IC, 10, 5), IncidentPlan.targetHp(Config, IC, 10, 40)
		check(
			b / a > 12 and b / a < 16,
			string.format("5 to 40 grows with the heroes' damage (x%.1f)", b / a)
		)
		check(IncidentPlan.objectHp(Config, 10, 10) == 900, "objectHp unchanged (side quests use it)")
		check(has(IS, "IncidentPlan.targetHp(Config, IC, row.hits, robotLevel(inc))"), "incident objects")
		check(has(ES, "IncidentPlan.targetHp(Config, EC, hits, robotLevel(ev))"), "event targets")
		check(has(ES, "IncidentPlan.targetHp(Config, EC, d.hits, robotLevel(ev))"), "the train")
		check(
			has(CS, "IncidentPlan.targetHp(Config, Config.Contracts, def.hits, robotLevel(r))"),
			"contract pylons"
		)
		check(
			has("src/server/Services/SideQuestService.luau", "IncidentPlan.objectHp(Config, S.hits, S.level)"),
			"side quests untouched (Lane B)"
		)
	end)

	test("Polish pass 22 #2: incident, event and contract robots on the level curve", function()
		-- (polish pass 23, updated on purpose) the multiplier is folded into every robot's one level curve
		-- (Formulas.robotScale): the same robots, x1 under the curve's start, tougher past it, and no service
		-- multiplies on top any more
		local function m(L: number): number
			return Formulas.robotScale(Config, L) / Formulas.robotScale(OLD, L)
		end
		check(m(5) == 1, "level 5: as it was")
		check(m(Config.Enemies.scale.curve.from) == 1, "from: as it was")
		check(m(40) > 2 and m(40) < 3.5, string.format("level 40: x%.2f", m(40)))
		check(
			not has(IS, "squadMult") and not has(ES, "squadMult") and not has(CS, "squadMult"),
			"one source"
		)
		check(has(NS, "function EnemyService.resize(id: number, maxHp: number)"), "resize keeps the share")
		check(has(NS, "e.health = math.max(1, e.health / e.maxHealth * maxHp)"), "never a refill")
	end)

	test("Polish pass 22 #3: lone goal robots follow the crowd, the runner bolts", function()
		local IC = Config.Incidents
		for _, k in { "leader", "find", "tug", "runner", "convoy", "barrage", "unmask" } do
			check(IncidentPlan.singleKind({ kind = k, def = {} }), k .. " is a lone-robot step")
		end
		check(IncidentPlan.singleKind({ kind = "defeat", def = { keep = true } }), "the fake's scrap step")
		check(not IncidentPlan.singleKind({ kind = "defeat", def = {} }), "a squad is not")
		check(IncidentPlan.singleMult(IC, "leader") == IC.single.leader.hp, "the leader's solo health")
		check(
			IncidentPlan.singleMult(IC, "unmask") == IC.single.unmask.hp,
			"the fake (on its row's hpMult 0.5)"
		)
		local hp, max = IncidentPlan.crowdHp(IC.crowd, 500, 1000, 1000, 3, IC.crowd.single)
		check(
			max == math.floor(1000 * (1 + IC.crowd.single * 2) + 0.5) and hp == max / 2,
			"three heroes, at its share"
		)
		check(has(IS, 'lone(inc, lead[1], "leader")'), "the leader")
		check(has(IS, 'squad(inc, step.spawn :: any, here, 7, true, "find")'), "the Mimic")
		check(has(IS, 'squad(inc, step.spawn :: any, ahead, 3, true, "tug")'), "the Grappler")
		check(
			has(IS, 'lone(inc, id, "runner")') and has(IS, 'lone(inc, id, "convoy")'),
			"the runner, the medics"
		)
		check(
			has(IS, 'lone(inc, id, "unmask")') and has(IS, "inc.single = { [id] = base }"),
			"the fake, both steps"
		)
		check(
			has(IS, "IncidentPlan.crowdHp(C, e.health, e.maxHealth, base, inc.crowd :: number, C.single)"),
			"grown"
		)
		check(has(IS, "inc.bolt = now + lead"), "the runner bolts once spotted")
	end)

	test("Polish pass 22 #4: rescue incidents and the twin follow the crowd", function()
		local IC = Config.Incidents
		check(IncidentPlan.crowdCitizens(IC, 3, 1) == 3, "alone: 3")
		check(
			IncidentPlan.crowdCitizens(IC, 3, 4) == 3 + math.floor(IC.crowd.citizens.each * 3 + 0.5),
			"four"
		)
		check(IncidentPlan.crowdCitizens(IC, 3, 99) == 3 + IC.crowd.citizens.maxAdd, "capped")
		check(IncidentPlan.crowdCitizens(IC, 1, 6) == 1, "the cat stays one cat")
		check(IncidentPlan.crowdCitizens(OLD.Incidents, 3, 6) == 3, "no citizens row: as it was")
		check(
			has(IS, "inc.addCitizen(step.need)") and has(IS, "inc.addCitizen = addOne"),
			"the server adds them"
		)
		check(not string.find(IC.templates.TowerFire.text, "%d"), "Tower fire's text names no count")
		check(
			has(ES, "C.twin") and has(ES, "ev.twinBase = if te then te.maxHealth else nil"),
			"the twin grows"
		)
		check(not has(ES, "squadMult"), "the twin on the level curve (polish pass 23: from its spawn)")
		-- BossMath.hpScale is the curve both read
		check(BossMath.hpScale(Config, 20) == 1, "the curve is level 20's")
		check(EventPlan.crowdN(Config.Events, 4, 1) == 4, "pass 21's crowd rows unchanged")
	end)
end
