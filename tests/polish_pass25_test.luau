-- The twenty-fifth polish pass (2026-11-26): the first 30 minutes and early progression after the balance passes
-- (pass 13's ability numbers, pass 14's weapons, pass 22's activity lengths, pass 23's robot curve, pass 24's PvP).
-- No new feature, no save change. #0 walks a new hero from the prologue's end to level 15 (tests/first30_sim.luau:
-- the guide's pointer, the nearest incident, the Act 1 missions, contracts, the first world boss) and prints the
-- timeline before > after (FIRST30_REPORT=1 prints both whole timelines too).
-- The list is notes/Polish Pass.md ("Twenty-fifth pass"); the Studio checks are notes/Tasks.md 2700-2749. Called
-- from tests/run.luau:
--   require("./polish_pass25_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 25" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local AbilityRules = require("../src/shared/AbilityRules")
	local IncidentPlan = require("../src/shared/IncidentPlan")
	local GuidePlan = require("../src/shared/GuidePlan")
	local Progress = require("../src/shared/Progress")
	local StoryPlan = require("../src/shared/StoryPlan")
	local Sim = require("./first30_sim")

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

	-- the config before this pass: incident clocks ran from the spawn, the trucks at 9 and 10 studs/s, the rookie
	-- boost on every pay (the old first-boss promise counts from joining: the sim's promiseFromJoin)
	local function before(): any
		local C = table.clone(Config)
		C.Incidents = table.clone(Config.Incidents)
		C.Incidents.spawner = table.clone(Config.Incidents.spawner)
		C.Incidents.spawner.clock = nil
		C.Economy = table.clone(Config.Economy)
		C.Economy.rookie = table.clone(Config.Economy.rookie)
		C.Economy.rookie.gap = nil
		C.Contracts = table.clone(Config.Contracts)
		C.Contracts.types = table.clone(Config.Contracts.types)
		for id, speed in { Escort = 9, GetawayRun = 10 } do
			C.Contracts.types[id] = table.clone(Config.Contracts.types[id])
			C.Contracts.types[id].speed = speed
		end
		return C
	end
	local OLD = before()

	---------------------------------------------------------------------------
	-- #0 the first-30 timeline
	---------------------------------------------------------------------------
	local runs: any = nil
	local function measure(): any
		if runs then
			return runs
		end
		runs = {}
		for _, side in { "hero", "villain" } do
			for _, between in { 0, 2 } do
				local key = side .. between
				runs[key] = {
					old = Sim.run(OLD, { side = side, between = between, promiseFromJoin = true }),
					new = Sim.run(Config, { side = side, between = between }),
				}
			end
		end
		return runs
	end
	local function lv(r: any, L: number): string
		local t = r.levelAt[L]
		return if t then Sim.fmt(t) else "-"
	end
	local function first(r: any, kind: string): string
		local t = r.firsts[kind]
		return if t then Sim.fmt(t) else "-"
	end
	local function leastLeft(r: any): number
		local short = 1
		for _, x in r.incidents do
			short = math.min(short, x.left / x.limit)
		end
		return short
	end
	local function missed(r: any): boolean
		for _, m in r.moments do
			if m.kind == "missed" then
				return true
			end
		end
		return false
	end

	test(
		"Polish pass 25 #0: a new hero's first 30 minutes: level 5 early, nothing runs out, no dead stretch",
		function()
			local m = measure()
			print("\n  Polish pass 25: a new hero from the prologue's end (min:s), before > after")
			print(
				"  run            | L2   L3   L4   L5   L10   L15  | 1st gear | 1st skill | 1st rank | longest gap"
			)
			for _, key in { "hero0", "hero2", "villain0", "villain2" } do
				for _, w in { "old", "new" } do
					local r = m[key][w]
					print(
						string.format(
							"  %-8s %-5s | %s %s %s %s %s %s | %s | %s | %s | %.0f s (dead %.0f s), boss %s, least left %.0f%%, %d ran out",
							key,
							w,
							lv(r, 2),
							lv(r, 3),
							lv(r, 4),
							lv(r, 5),
							lv(r, 10),
							lv(r, 15),
							first(r, "gear"),
							first(r, "learn"),
							first(r, "rank"),
							r.longestGap,
							r.longestDead,
							if missed(r) then "in the prologue" else first(r, "boss"),
							leastLeft(r) * 100,
							r.fails
						)
					)
				end
			end
			if process.env.FIRST30_REPORT then
				for _, key in { "hero0", "hero2" } do
					for _, w in { "old", "new" } do
						for _, l in Sim.report(Config, m[key][w], key .. " " .. w) do
							print("  " .. l)
						end
					end
				end
			end
			for key, pair in m do
				local r = pair.new
				check(r.final.level >= 15, key .. ": reaches level 15")
				check(
					(r.levelAt[5] or math.huge) <= 4 * 60,
					key .. ": level 5 within 4 minutes of the prologue's end"
				)
				local at15 = r.levelAt[15] or math.huge
				-- (nate's card 2026-11-26, "Slow levels 10 to 15 a bit": level 15 near 50 minutes, was 26 to 35)
				check(
					at15 >= 38 * 60 and at15 <= 55 * 60,
					key .. ": level 15 at 38 to 55 minutes (" .. at15 .. " s)"
				)
				check((r.firsts.gear or math.huge) <= 5 * 60, key .. ": a first gear drop within 5 minutes")
				check((r.firsts.learn or math.huge) <= 5 * 60, key .. ": a first new skill within 5 minutes")
				check(r.fails == 0, key .. ": no incident runs out on a new hero")
				check(leastLeft(r) >= 0.9, key .. ": every incident has nearly all its limit on arrival")
				check(not missed(r), key .. ": the first world boss never lands during the prologue")
				check(
					(r.firsts.boss or math.huge) <= 10 * 60,
					key .. ": the first world boss within 10 minutes"
				)
				check(r.longestGap <= 120, key .. ": no stretch over 2 minutes without something new")
				check(r.longestDead <= 30, key .. ": no travel or wait over 30 s")
			end
			-- before: the boss promised from joining landed in the prologue, and some incidents were half run out
			check(missed(m.hero0.old), "the old promise put the first boss in the prologue")
			check(
				leastLeft(m.hero2.old) < leastLeft(m.hero2.new),
				"the clock hold gives more time on arrival"
			)
		end
	)

	---------------------------------------------------------------------------
	-- #1 a newly opened skill slot fills anywhere
	---------------------------------------------------------------------------
	test("Polish pass 25 #1: filling a newly opened slot needs no safehouse, a swap still does", function()
		local old = { set = "Lightning", skills = { "a", "b" } }
		check(
			AbilityRules.fillsOnly(old, { set = "Lightning", skills = { "a", "b", "c" } }),
			"a third skill added"
		)
		check(
			AbilityRules.fillsOnly(
				{ set = "Lightning", skills = { "a", "b", "c", "d" } },
				{ set = "Lightning", skills = { "a", "b", "c", "d" }, super = "s" }
			),
			"the super added"
		)
		check(
			not AbilityRules.fillsOnly(old, { set = "Lightning", skills = { "b", "a", "c" } }),
			"a reorder is a swap"
		)
		check(
			not AbilityRules.fillsOnly(old, { set = "Lightning", skills = { "a", "c" } }),
			"a replaced skill"
		)
		check(
			not AbilityRules.fillsOnly(old, { set = "Lightning", skills = { "a", "b" } }),
			"no change is no fill"
		)
		check(not AbilityRules.fillsOnly(old, { set = "Fire", skills = { "a", "b", "c" } }), "another set")
		check(not AbilityRules.fillsOnly(nil, { set = "Lightning", skills = { "a" } }), "no loadout yet")
		check(
			not AbilityRules.fillsOnly(
				{ set = "Lightning", skills = { "a" }, super = "s" },
				{ set = "Lightning", skills = { "a", "b" }, super = "t" }
			),
			"a changed super"
		)
		check(
			has(
				SV .. "AbilityService.luau",
				"AbilityRules.fillsOnly(hero.loadouts[index] or hero.loadout, loadout)"
			),
			"setLoadout lets a fill through away from a safehouse"
		)
		check(has(SV .. "AbilityService.luau", "SafehouseService.canSwap(hero)"), "a swap still asks canSwap")
	end)

	---------------------------------------------------------------------------
	-- #2 an incident's clock waits for a hero; #3 its movers too
	---------------------------------------------------------------------------
	test("Polish pass 25 #2-#3: an incident's clock and movers wait until a hero gets there", function()
		local C = Config.Incidents.spawner.clock
		check(C ~= nil and C.near > 0 and C.wait > 0, "Incidents.spawner.clock is set")
		local IC = Config.Incidents
		local inc: any = { started = 10, deadline = 110, done = false, failed = false }
		check(not IncidentPlan.holdClock(IC, inc, 40, false, 30), "held while nobody is near")
		check(inc.started == 40 and inc.deadline == 140, "the whole limit kept")
		check(IncidentPlan.holdClock(IC, inc, 50, true, 40), "runs once a hero is near")
		check(inc.clocked and inc.started == 40 and inc.deadline == 140, "and stays where it was then")
		check(IncidentPlan.holdClock(IC, inc, 90, false, 80), "never held again")
		local late: any = { started = 0, deadline = 100, done = false, failed = false }
		check(IncidentPlan.holdClock(IC, late, C.wait + 1, false, C.wait + 1), "runs after clock.wait anyway")
		check(late.deadline == 100, "from its spawn then")
		local off = table.clone(IC)
		off.spawner = table.clone(IC.spawner)
		off.spawner.clock = nil
		local any: any = { started = 0, deadline = 100, done = false, failed = false }
		check(
			IncidentPlan.holdClock(off, any, 5, false, 5),
			"without the setting it runs from the spawn, as before"
		)
		check(
			has(
				SV .. "IncidentService.luau",
				"IncidentPlan.holdClock(IC, inc.plan, now, near, now - inc.born)"
			),
			"IncidentService holds each clock"
		)
		check(has(SV .. "IncidentService.luau", "elseif not plan.clocked then"), "movers wait for the clock")
	end)

	---------------------------------------------------------------------------
	-- #4 the first boss promise counts from the prologue's end
	---------------------------------------------------------------------------
	test("Polish pass 25 #4: a new hero's first-boss promise starts when the prologue ends", function()
		local b = SV .. "BossService.luau"
		check(has(b, "local function openingDone("), "the prologue check")
		check(has(b, "promiseNewHeroes(now)"), "a hero out of the prologue gets the promise while waiting")
		check(has(b, "promised[player] = nil"), "the promise is forgotten when they leave")
	end)

	---------------------------------------------------------------------------
	-- #5-#8 the guide's radio
	---------------------------------------------------------------------------
	test(
		"Polish pass 25 #5-#8: the radio's move training, unlock and side lines wait for the right moment",
		function()
			local cost = Config.Move.ranks.costs[2]
			local L = Config.Move.ranks.levels[2]
			local line, later = GuidePlan.powerAt(Config, L, L - 1, cost - 1)
			check(line == nil and later == cost, "a rank the hero cannot pay for waits (its cost)")
			line, later = GuidePlan.powerAt(Config, L, L - 1, cost)
			check(line == "powerRank" and later == nil, "said once it can be paid")
			check(
				GuidePlan.powerAt(Config, L, L - 1) == "powerRank",
				"without Credits every rank counts, as before"
			)
			local g = "src/client/Controllers/GuideClient.luau"
			check(
				has(g, "GuidePlan.unlockAt(Config, st, p.lvl, p.from)"),
				"an unlock line resolves when it is said"
			)
			check(has(g, "local c = State.profile.currency"), "Credits from the profile")
			check(has(g, "cost = later"), "the move training line queued with its cost")
			check(has(g, "if busy() then"), "waits are paused in a pocket or the prologue")
		end
	)

	---------------------------------------------------------------------------
	-- #9 no refill under the Downed ring
	---------------------------------------------------------------------------
	test("Polish pass 25 #9: a level up does not refill a Downed hero", function()
		check(has(SV .. "HeroService.luau", "if hero.alive and not hero.downed then"), "only a standing hero")
	end)

	---------------------------------------------------------------------------
	-- #10 the rookie boost on a pay far above the hero
	---------------------------------------------------------------------------
	test(
		"Polish pass 25 #10: the rookie boost is left out of a boss or event paid far above the hero",
		function()
			local R = Config.Economy.rookie
			check(R.gap ~= nil and R.gap > 0, "Economy.rookie.gap is set")
			check(Progress.rookie(Config, 3) == R.renown[3], "a hero's own pay keeps the boost")
			check(Progress.rookie(Config, 3, 3 + R.gap) == R.renown[3], "within the gap too")
			check(Progress.rookie(Config, 3, 4 + R.gap) == 1, "past it, none")
			check(Progress.rookie(OLD, 3, 15) == R.renown[3], "before: boosted at any level")
			check(
				has(SV .. "BossService.luau", "addRenown(player, renown, false, f.level)"),
				"the boss pays its level"
			)
			check(
				has(SV .. "BossService.luau", "addRenown(player, br, false, f.level)"),
				"the boss bounty too"
			)
			check(
				has(SV .. "EventService.luau", "addRenown(player, renown, false, ev.level)"),
				"an event too"
			)
			check(
				has(SV .. "EconomyService.luau", "Progress.rookie(Config, hero.level, payLevel)"),
				"EconomyService"
			)
		end
	)

	---------------------------------------------------------------------------
	-- #11 the trucks
	---------------------------------------------------------------------------
	test("Polish pass 25 #11: the escort trucks walk the route in under a minute", function()
		for _, id in { "Escort", "GetawayRun" } do
			local c = Config.Contracts.types[id]
			check(c.goal / c.speed <= 45, id .. " route under 45 s of walking")
			check(c.speed > OLD.Contracts.types[id].speed, id .. " quicker than before")
		end
	end)

	---------------------------------------------------------------------------
	-- #13 unlock lines in the story's order
	---------------------------------------------------------------------------
	test("Polish pass 25 #13: an unlock names a story mission only when it is open to play", function()
		local story: any = { missions = 0, choices = {}, opening = 0 }
		StoryPlan.clear(story, 1)
		local copy = Config.Story.missions[4]
		local framed = Config.Story.missions[3]
		check(
			string.find(Progress.unlockAt(Config, copy.minLevel) or "", copy.name, 1, true) ~= nil,
			"without a story: named at its level, as before"
		)
		check(
			string.find(Progress.unlockAt(Config, copy.minLevel, story) or "", copy.name, 1, true) == nil,
			"with the Safehouse still to play it is not named"
		)
		StoryPlan.clear(story, 2)
		check(
			string.find(Progress.unlockAt(Config, framed.minLevel, story) or "", framed.name, 1, true) ~= nil,
			"the next mission in order is"
		)
		local at = Progress.nextUnlock(Config, 1, story)
		check(at ~= nil, "nextUnlock still finds something")
	end)
end
