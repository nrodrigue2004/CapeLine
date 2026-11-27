-- The twenty-fourth polish pass (2026-11-26): PvP fairness and feel after the balance passes (pass 13's ability numbers,
-- pass 14's weapons, pass 16's borrowed-skill scaling, pass 23's robot curve). No new feature, no save change.
-- #0 is the time-to-kill table (tests/pvp_sim.luau over the balance sim's model): two flagged heroes one on one at
-- levels 10, 15, 30 and 40, level gaps, every path, the weakest and strongest gear; it prints before > after.
-- The list is notes/Polish Pass.md ("Twenty-fourth pass"); the Studio checks are notes/Tasks.md 2650-2699. Called
-- from tests/run.luau:
--   require("./polish_pass24_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 24" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local PvpRules = require("../src/shared/PvpRules")
	local Status = require("../src/shared/Status")
	local HqRules = require("../src/shared/HqRules")
	local Sim = require("./balance_sim")
	local PS = require("./pvp_sim")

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

	-- the config before this pass: no PvP damage scale or level band, no warning memory, no hold or caps
	local function before(): any
		local C = table.clone(Config)
		C.Pvp = table.clone(Config.Pvp)
		C.Pvp.damage = nil
		C.Pvp.levelBand = nil
		C.Pvp.crater = table.clone(Config.Pvp.crater)
		C.Pvp.crater.rewarn = nil
		C.Pvp.flag = table.clone(Config.Pvp.flag)
		C.Pvp.flag.safeHold = nil
		C.Pvp.protectHoldMax = nil
		C.Pvp.farm = table.clone(Config.Pvp.farm)
		C.Pvp.farm.perHour = nil
		C.Pvp.loss = table.clone(Config.Pvp.loss)
		C.Pvp.loss.perHour = nil
		C.Hq = table.clone(Config.Hq)
		C.Hq.bossSim = { hp = 60000, time = 60, slamEvery = 6, slamRadius = 14 }
		return C
	end
	local OLD = before()

	---------------------------------------------------------------------------
	-- #0 the time-to-kill table
	---------------------------------------------------------------------------
	local function stats(C: any, al: number, tl: number, kit: string?): any
		local rows, med = PS.row(C, al, tl, kit)
		local lo, hi, los, his = math.huge, 0, "", ""
		for set, t in rows do
			if t < lo then
				lo, los = t, set
			end
			if t > hi then
				hi, his = t, set
			end
		end
		return { med = med, lo = lo, hi = hi, los = los, his = his }
	end
	local function burst(C: any, L: number): (number, string)
		local PC = PS.config(C)
		local frail = math.huge
		for _, set in C.Abilities.sets do
			frail = math.min(frail, PS.hero(C, set, L, nil, L).pvpHealth)
		end
		local worst, wid = 0, "-"
		for _, set in C.Abilities.sets do
			local sh, id = PS.burst(PC, PS.hero(C, set, L, nil, L), frail)
			if sh > worst then
				worst, wid = sh, id or "-"
			end
		end
		return worst, wid
	end
	local LEVELS = PS.LEVELS
	local GAPS = { { 15, 10 }, { 20, 10 }, { 30, 20 }, { 40, 30 }, { 40, 15 }, { 40, 10 } }
	local table0: any = nil
	local function measure(): any
		if table0 then
			return table0
		end
		local out = { same = {}, gaps = {}, gear = {} }
		for _, L in LEVELS do
			local b0, b0id = burst(OLD, L)
			local b1, b1id = burst(Config, L)
			out.same[L] = {
				old = stats(OLD, L, L),
				new = stats(Config, L, L),
				burstOld = b0,
				burstOldId = b0id,
				burstNew = b1,
				burstNewId = b1id,
			}
			out.gear[L] = {
				old = { stats(OLD, L, L, "low").med, stats(OLD, L, L, "top").med },
				new = { stats(Config, L, L, "low").med, stats(Config, L, L, "top").med },
			}
		end
		for _, g in GAPS do
			local a, b = g[1], g[2]
			local function edge(C: any): (number, number)
				local up = stats(C, a, b).med
				local down = stats(C, b, a).med
				return up, down
			end
			local u0, d0 = edge(OLD)
			local u1, d1 = edge(Config)
			table.insert(out.gaps, { a = a, b = b, u0 = u0, d0 = d0, u1 = u1, d1 = d1 })
		end
		table0 = out
		return out
	end

	test(
		"Polish pass 24 #0: PvP time to kill: no one-shots, about 12 s at every level, level gaps an edge",
		function()
			local m = measure()
			print(
				"\n  Polish pass 24: PvP seconds to beat a typical flagged hero (model: everything ready, every hit lands)"
			)
			print(
				"  level | median before > after | quickest path | slowest path | hardest cast (share of the frailest)"
			)
			for _, L in LEVELS do
				local s = m.same[L]
				print(
					string.format(
						"  %5d | %5.1f > %4.1f | %4.1f > %4.1f (%s) | %4.1f > %4.1f (%s) | %.2f (%s) > %.2f",
						L,
						s.old.med,
						s.new.med,
						s.old.lo,
						s.new.lo,
						s.new.los,
						s.old.hi,
						s.new.hi,
						s.new.his,
						s.burstOld,
						s.burstOldId,
						s.burstNew
					)
				)
			end
			print("  level gap | higher on lower | lower on higher | edge before > after")
			for _, g in m.gaps do
				print(
					string.format(
						"  %2d on %2d  | %4.1f > %4.1f | %4.1f > %4.1f | %.1fx > %.1fx",
						g.a,
						g.b,
						g.u0,
						g.u1,
						g.d0,
						g.d1,
						g.d0 / g.u0,
						g.d1 / g.u1
					)
				)
			end
			print(
				"  gear at a level: weakest kit (Common +0) vs best (Legendary +6), median seconds before > after"
			)
			for _, L in LEVELS do
				local g = m.gear[L]
				print(
					string.format(
						"  %5d | %4.1f / %4.1f > %4.1f / %4.1f",
						L,
						g.old[1],
						g.old[2],
						g.new[1],
						g.new[2]
					)
				)
			end
			local cap = Config.Pvp.damage.hitCap
			for _, L in LEVELS do
				local s = m.same[L]
				check(
					s.new.med >= 10 and s.new.med <= 14,
					"level "
						.. L
						.. ": a typical fight lasts about 12 s, 10-14 (nate's card 2026-11-26) ("
						.. s.new.med
						.. ")"
				)
				check(
					s.new.lo >= 5,
					"level " .. L .. ": no path wins in a blink (" .. s.new.los .. " " .. s.new.lo .. ")"
				)
				check(
					s.new.hi <= 24,
					"level " .. L .. ": no path needs 24 s+ (" .. s.new.his .. " " .. s.new.hi .. ")"
				)
				check(
					s.burstNew <= cap + 0.05,
					"level " .. L .. ": no cast takes over the cap (" .. s.burstNew .. ")"
				)
				check(s.new.med > s.old.med * 2, "level " .. L .. ": fights were an opener's worth before")
				local g = m.gear[L]
				check(g.new[1] / g.new[2] <= 1.2, "level " .. L .. ": gear is a small edge (compression)")
			end
			check(
				m.same[30].burstOld >= 1 and m.same[40].burstOld >= 1,
				"before: a super one-shot a level 30 or 40 hero"
			)
			for _, g in m.gaps do
				local edge = g.d1 / g.u1
				if g.a - g.b <= 10 then
					check(
						edge <= 2.8,
						g.a .. " on " .. g.b .. ": a 10-level gap is an edge, not the fight (" .. edge .. ")"
					)
				end
				check(edge >= 1.2, g.a .. " on " .. g.b .. ": the higher hero keeps its edge")
				-- (longer fights let ranks, mods and slots show, so a 10-level edge can grow a little from an opener's)
				if g.a - g.b >= 15 then
					check(
						edge < (g.d0 / g.u0) * 0.75,
						g.a .. " on " .. g.b .. ": a wide gap no longer decides it alone"
					)
				end
				check(g.d1 <= 30, g.a .. " on " .. g.b .. ": even far below, a fight ends inside 30 s")
			end
		end
	)

	test("Polish pass 24 #0b: PvP damage scale, hit cap and level band rules", function()
		local base = { power = 300, pvpPower = 300, maxHealth = 1000, pvpHealth = 1000 }
		check(
			PvpRules.damage(Config, 100, base) == 100,
			"no fight level: the old rule (other tests and callers)"
		)
		local s10, s40 = PvpRules.damageScale(Config, 10), PvpRules.damageScale(Config, 40)
		check(s10 > s40 and s40 > 0, "the scale falls with the fight's level (" .. s10 .. ", " .. s40 .. ")")
		check(PvpRules.damageScale(Config, 1) == s10, "flat under the first point")
		check(PvpRules.damageScale(OLD, 30) == 1, "no row: 1")
		local ctx = table.clone(base) :: any
		ctx.level = 40
		check(math.abs(PvpRules.damage(Config, 100, ctx) - 100 * s40) < 1e-6, "scaled at the fight's level")
		check(
			PvpRules.damage(Config, 1e6, ctx) == Config.Pvp.damage.hitCap * 1000,
			"one hit takes at most hitCap of the target's health"
		)
		check(
			PvpRules.levels(Config, 10, 40) == 40 - Config.Pvp.levelBand,
			"the lower hero is lifted to the band"
		)
		check(PvpRules.levels(Config, 40, 10) == 40, "the higher hero keeps its level")
		check(PvpRules.levels(Config, 30, 32) == 30, "inside the band: its own level")
		check(PvpRules.levels(OLD, 10, 40) == 10, "no band: its own level")
		check(
			has(SV .. "FlagService.luau", "PvpRules.levels(Config, attacker.level, target.level)")
				and has(SV .. "FlagService.luau", "PvpRules.levels(Config, target.level, attacker.level)")
				and has(SV .. "FlagService.luau", "level = math.max(attacker.level, target.level)"),
			"FlagService.damage reads both"
		)
		local keys = {}
		for _, k in Config.Balance.keys do
			keys[k.path] = true
		end
		check(
			keys["Pvp.damage.scale.*.2"] and keys["Pvp.damage.hitCap"] and keys["Pvp.levelBand"],
			"live tuning ranges for the three"
		)
	end)

	---------------------------------------------------------------------------
	-- crowd control
	---------------------------------------------------------------------------
	-- three attackers casting a stun (1.5 s), a float (2 s) and a knockup (1 s) whenever the target can act again
	local function chainHeld(dr: any?): number
		local book = Status.new()
		local held, t = 0, 0
		local kinds = { { "stun", 1.5 }, { "float", 2 }, { "knockup", 1 } }
		while t < 12 do
			if Status.canAct(book, t) then
				for _, k in kinds do
					if Status.apply(book, k[1], k[2], t, { pvp = true, dr = dr }) > 0 then
						break
					end
				end
			end
			if not Status.canAct(book, t) then
				held += 0.1
			end
			t += 0.1
		end
		return held
	end

	test("Polish pass 24 #1: a stun, a float and a knockup share one diminishing count in PvP", function()
		local dr = Config.Pvp.dr
		local book = Status.new()
		check(Status.apply(book, "stun", 2, 0, { pvp = true, dr = dr }) == 2, "first stun full")
		check(Status.apply(book, "float", 2, 1, { pvp = true, dr = dr }) == 0, "a float right after: immune")
		check(
			Status.apply(book, "knockup", 1, 5.5, { pvp = true, dr = dr }) == 0.5,
			"a knockup after: halved"
		)
		check(Status.apply(book, "root", 2, 6, { pvp = true, dr = dr }) == 2, "a root keeps its own count")
		check(Status.apply(book, "slow", 2, 6, { pvp = true, dr = dr }) == 2, "slows have none")
		local old = Status.new()
		Status.apply(old, "stun", 2, 0, { pvp = true })
		check(Status.apply(old, "float", 2, 2, { pvp = true }) == 2, "before: a float had no count at all")
		local h0, h1 = chainHeld(nil), chainHeld(dr)
		print(string.format("  three-hold chain over 12 s: held %.1f s > %.1f s", h0, h1))
		check(h0 >= 8 and h1 <= 5, "a chain of holds no longer locks a hero down")
		check(
			has(SV .. "HeroService.luau", "pvp = true, dr = Config.Pvp.dr"),
			"every hold on a hero reads Config.Pvp.dr (window, immunity, families)"
		)
		check(
			has(
				SV .. "CombatService.luau",
				-- (polish pass 39) the call says it is PvP (the Steady Beam perk counts half there)
				'if HeroService.cc(target, "knockup", math.min(dur, 1), nil, resist, true) <= 0 then'
			),
			"a knockup the count turns away does not lift the hero"
		)
	end)

	-- nate's card 2026-11-26 ("Close the PvP gap further": "Tighter: ranks count less"): a lower hero's ranks lift to
	-- the higher hero's level's typical ranks (Pvp.rankLift), levelBand 5 > 3
	test("Polish pass 24 #0c: a lower hero's ranks lift in PvP (nate's card)", function()
		local AbilityRules = require("../src/shared/AbilityRules")
		local id: string? = nil
		for _, k in Config.Abilities.order do
			local r = Config.Abilities.list[k]
			if r.slot == "skill" and not r.weapon and (r.coeff or 0) > 0 then
				id = k
				break
			end
		end
		check(id ~= nil, "a ranked damage skill to test with")
		if not id then
			return
		end
		check(PvpRules.liftRank(Config, "skill", 10) == 1, "rank 1 under 15")
		check(PvpRules.liftRank(Config, "skill", 40) == 5, "rank 5 at 40")
		check(PvpRules.liftRank(Config, "super", 40) == 2, "super rank 2 at 40")
		check(PvpRules.liftRank(Config, "basic", 40) == 1, "a basic has no ranks")
		local eff1 = AbilityRules.effective(Config, id, 1, nil)
		local up = PvpRules.rankFactor(Config, eff1, 10, 40, AbilityRules.effective)
		local want = AbilityRules.effective(Config, id, 5, 1).coeff
			/ AbilityRules.effective(Config, id, 1, 1).coeff
		check(
			math.abs(up - math.max(1, want)) < 1e-9,
			"a rank 1 skill at 10 hits a 40 at rank 5's coeff (" .. up .. ")"
		)
		check(up >= 1 + Config.Abilities.rankCoeff - 1e-9, "at least rank 2's +10%")
		check(
			PvpRules.rankFactor(Config, eff1, 40, 10, AbilityRules.effective) == 1,
			"the higher hero: its own ranks"
		)
		check(
			PvpRules.rankFactor(Config, eff1, 30, 31, AbilityRules.effective) == 1,
			"inside the band: its own ranks"
		)
		local eff5 = AbilityRules.effective(Config, id, 5, 1)
		check(
			PvpRules.rankFactor(Config, eff5, 10, 40, AbilityRules.effective) == 1,
			"already ranked: nothing more"
		)
		check(
			PvpRules.rankFactor(Config, { id = "nope" }, 10, 40, AbilityRules.effective) == 1,
			"unknown ids: 1"
		)
		check(Config.Pvp.levelBand == 3, "levelBand 3 (nate's card)")
		check(
			has(
				SV .. "FlagService.luau",
				"PvpRules.rankFactor(Config, eff, attacker.level, target.level, AbilityRules.effective)"
			)
				and has(SV .. "CombatService.luau", 'eff.slot == "super" or eff.combo == true, eff)')
				and has(
					SV .. "CombatService.luau",
					'raw = FlagService.damage(hero, cand.owner, raw, eff.slot == "super", eff)'
				),
			"both PvP hit paths send the hit's numbers"
		)
		-- the gap table with the lift: about 1.5x where both heroes have a super, under 2x where the lower has none yet
		local m = measure()
		for _, g in m.gaps do
			local edge = g.d1 / g.u1
			local cap = if g.b >= Config.Abilities.superLevel then 1.5 else 2
			check(
				edge <= cap,
				g.a .. " on " .. g.b .. ": edge " .. string.format("%.2f", edge) .. " <= " .. cap
			)
		end
	end)

	test("Polish pass 24 #2: a PvP hit the target fully avoided carries no hold or knockback", function()
		check(
			has(
				SV .. "CombatService.luau",
				"if not killed and ((dmg > 0 and dealt <= 0) or (dmg <= 0 and (target.dodgeUntil or 0) > os.clock())) then"
			)
				and has(
					SV .. "CombatService.luau",
					"		noStatus = true\n	end\n	local pos = HeroService.position(target)"
				),
			"pvpHit: a dodge, parry, evade or full block stops its statuses (as robots' hits)"
		)
	end)

	---------------------------------------------------------------------------
	-- the Crater, safe areas and protection
	---------------------------------------------------------------------------
	-- a hero stepping in for `inFor` s and out for `outFor` s over a minute: seconds it was forced into PvP
	local function dance(C: any, inFor: number, outFor: number): number
		local f = PvpRules.newFlag()
		local t, forced = 0, 0
		while t < 60 do
			local cycle = t % (inFor + outFor)
			PvpRules.craterStep(C, f, cycle < inFor, 15, t)
			if f.crater == "in" then
				forced += 0.25
			end
			t += 0.25
		end
		return forced
	end

	test(
		"Polish pass 24 #3: running in and out of the Crater no longer keeps a hero in the warning",
		function()
			local f = PvpRules.newFlag()
			PvpRules.craterStep(Config, f, true, 15, 0)
			PvpRules.craterStep(Config, f, true, 15, 3)
			PvpRules.craterStep(Config, f, false, 15, 3.2)
			PvpRules.craterStep(Config, f, false, 15, 3.2 + Config.Pvp.crater.outGrace)
			check(f.crater == "out", "out after the grace")
			check(PvpRules.craterStep(Config, f, true, 15, 10) == "warn", "back in: the warning")
			check(math.abs(f.warnUntil - (10 + 1.8)) < 1e-6, "only what was left of it (1.8 s)")
			check(PvpRules.craterStep(Config, f, true, 15, 11.9) == "in", "forced when that runs out")
			local g = PvpRules.newFlag()
			PvpRules.craterStep(Config, g, true, 15, 0)
			PvpRules.craterStep(Config, g, false, 15, 1)
			PvpRules.craterStep(Config, g, false, 15, 3)
			PvpRules.craterStep(Config, g, true, 15, 3 + Config.Pvp.crater.rewarn + 1)
			check(
				math.abs(g.warnUntil - (4 + Config.Pvp.crater.rewarn + Config.Pvp.crater.warn)) < 1e-6,
				"a fresh 5 s later"
			)
			local d0, d1 = dance(OLD, 4, 2), dance(Config, 4, 2)
			print(string.format("  in 4 s, out 2 s for a minute: forced into PvP %.1f s > %.1f s", d0, d1))
			check(d0 == 0 and d1 >= 20, "the dance was never forced; now it is")
			-- LEAVE remembers too
			local h = PvpRules.newFlag()
			PvpRules.craterStep(Config, h, true, 15, 0)
			PvpRules.leaveWarn(h, 2)
			h.crater = "out"
			PvpRules.craterStep(Config, h, true, 15, 10)
			check(math.abs(h.warnUntil - 13) < 1e-6, "LEAVE then back: 3 s left, not 5")
			check(
				select(
					2,
					string.gsub(src(SV .. "FlagService.luau"), "PvpRules.leaveWarn%(f, os.clock%(%)%)", "")
				) == 2,
				"both LEAVE ways (the Crater and a control ring) remember it"
			)
		end
	)

	test("Polish pass 24 #4: no stepping out of a safehouse ring to hit and back in to hide", function()
		local f = PvpRules.newFlag()
		check(not PvpRules.safeHeld(Config, f, 0), "never hit: covered")
		PvpRules.noteHit(f, 100)
		check(PvpRules.safeHeld(Config, f, 100 + Config.Pvp.flag.safeHold - 0.1), "just hit: not covered")
		check(not PvpRules.safeHeld(Config, f, 100 + Config.Pvp.flag.safeHold), "cooled: covered again")
		check(not PvpRules.safeHeld(OLD, f, 101), "before: always covered")
		local F = SV .. "FlagService.luau"
		check(has(F, "safe = FlagService.pvpSafe(hero),"), "hits read pvpSafe")
		check(has(F, "FlagService.flagged(attacker) or FlagService.pvpSafe(attacker)"), "targets too")
		check(has(F, "PvpRules.noteHit(FlagService.flag(a), now)"), "the attacker's hit is noted")
		check(
			has(F, "if hero.scene or hero.phase or hero.traveling then\n\t\treturn true"),
			"HQ, pockets, scenes, phases and travel stay safe at once"
		)
	end)

	test(
		"Polish pass 24 #5: spawn protection counts from the step out of the safehouse; revives protected",
		function()
			local f = PvpRules.newFlag()
			PvpRules.protect(Config, f, 0)
			local t0 = 0
			while t0 <= 20 do -- FlagService's tick (4 a second), standing in the safehouse
				PvpRules.protectStep(Config, f, true, t0)
				t0 += 0.25
			end
			check(PvpRules.protected(f, 24), "still full while it stands in the safehouse")
			PvpRules.protectStep(Config, f, false, 20.25)
			check(PvpRules.protected(f, 24.9) and not PvpRules.protected(f, 25.1), "5 s from the step out")
			PvpRules.protectStep(Config, f, true, 21)
			check(not PvpRules.protected(f, 26), "back in does not hold it again")
			local o = PvpRules.newFlag()
			PvpRules.protect(OLD, o, 0)
			PvpRules.protectStep(OLD, o, true, 4)
			check(not PvpRules.protected(o, 6), "before: it ran out in the safehouse")
			local g = PvpRules.newFlag()
			PvpRules.protect(Config, g, 0)
			PvpRules.protectStep(Config, g, true, 1)
			PvpRules.endProtect(g)
			PvpRules.protectStep(Config, g, true, 2)
			check(not PvpRules.protected(g, 2.5), "attacking ends it as before")
			local k = PvpRules.newFlag()
			PvpRules.protect(Config, k, 0)
			local t = 0
			while t < Config.Pvp.protectHoldMax + 5 do
				PvpRules.protectStep(Config, k, true, t)
				t += 0.25
			end
			check(not PvpRules.protected(k, t + Config.Pvp.spawnProtect), "held at most protectHoldMax s")
			local r = PvpRules.newFlag()
			PvpRules.reviveProtect(Config, r, 50)
			check(
				PvpRules.protected(r, 51)
					and not PvpRules.protected(r, 50 + Config.Pvp.downed.reviveGrace + 0.01),
				"a revived hero: reviveGrace s"
			)
			check(
				has(SV .. "FlagService.luau", "PvpRules.protectStep(Config, f, FlagService.safe(hero), now)"),
				"ticked"
			)
			check(
				has(SV .. "DeathService.luau", "FlagService.reviveProtect(hero)"),
				"every revive (hold and Dawnburst)"
			)
		end
	)

	---------------------------------------------------------------------------
	-- rewards and losses
	---------------------------------------------------------------------------
	test("Polish pass 24 #6: one winner's paid wins an hour are capped (alt farming)", function()
		local L = PvpRules.newLedger()
		local even = { winnerLevel = 20, loserLevel = 20, sameSide = false, inBoss = false }
		local paid = 0
		for i = 1, Config.Pvp.farm.perHour + 3 do
			if PvpRules.win(Config, L, 1, 100 + i, i * 60, even) > 0 then
				paid += 1
			end
		end
		check(paid == Config.Pvp.farm.perHour, "perHour paid wins (" .. paid .. ")")
		local f, why = PvpRules.win(Config, L, 1, 999, 20 * 60, even)
		check(f == 0 and why == "cap", "past it: nothing, 'cap'")
		check(PvpRules.win(Config, L, 1, 998, 3700 + 60 * 3, even) == 1, "an hour later it pays again")
		local O = PvpRules.newLedger()
		local paid0 = 0
		for i = 1, 20 do
			paid0 += PvpRules.win(OLD, O, 1, 100 + i, i * 60, even)
		end
		check(paid0 == 20, "before: every one paid")
		check(PvpRules.win(Config, L, 2, 3, 0, even) == 1, "another winner is not touched")
	end)

	test(
		"Polish pass 24 #7: a hero ganked again and again pays a defeat's Credits at most 3 times an hour",
		function()
			local L = PvpRules.newLedger()
			local n = 0
			for i = 1, 6 do
				if PvpRules.lossOk(Config, L, 7, i * 100) then
					n += 1
				end
			end
			check(n == Config.Pvp.loss.perHour, "perHour losses (" .. n .. ")")
			check(PvpRules.lossOk(Config, L, 7, 100 + 3601), "the oldest drops off after an hour")
			check(PvpRules.lossOk(Config, L, 8, 600), "another hero is not touched")
			check(PvpRules.lossOk(OLD, PvpRules.newLedger(), 7, 0), "before: no cap")
			check(
				has(
					SV .. "DeathService.luau",
					"if loss > 0 and PvpRules.lossOk(Config, ledger, loserId, now) then"
				),
				"settle: only a defeat that would cost something counts, and the winner keeps its reward"
			)
			-- the loss itself stays small: at most 300 Credits, nothing under 500 on hand
			check(
				PvpRules.loss(Config, 400) == 0 and PvpRules.loss(Config, 1e6) == 300,
				"the loss row is unchanged"
			)
		end
	)

	test(
		"Polish pass 24 #8: every Fame rank reached has its rewards (rank 1's Rookie title was never paid)",
		function()
			local F = SV .. "FameService.luau"
			check(
				has(F, "for rank = 1, PvpRules.fameRank(Config, c.fame) do"),
				"on load, ranks 1 to the current"
			)
			check(has(F, "not Bits.get(profile[words], n)"), "only missing bits (idempotent)")
			check(
				Config.Story.unlocks.titles[Config.Pvp.fame.ranks[1].reward.title] ~= nil,
				"the Rookie title has a bit"
			)
		end
	)

	---------------------------------------------------------------------------
	-- the HQ boss sim
	---------------------------------------------------------------------------
	test("Polish pass 24 #9: the HQ boss sim follows the hero's level", function()
		print(
			"  HQ boss sim: health and a typical hero's seconds at 85% uptime (60 s to beat it), before > after"
		)
		for _, L in { 10, 20, 30, 40, 50 } do
			local dps = (Sim.typical(Config, L)) * 0.85
			local h0, h1 = HqRules.bossSimHp(OLD, L), HqRules.bossSimHp(Config, L)
			local t0, t1 = h0 / dps, h1 / dps
			print(string.format("  level %2d | %6d > %6d HP | %5.1f > %4.1f s", L, h0, h1, t0, t1))
			check(
				t1 >= 40 and t1 <= 57,
				"level " .. L .. ": a typical hero beats it with a little time to spare (" .. t1 .. ")"
			)
			check(h0 == 60000, "before: flat 60,000")
		end
		check(HqRules.bossSimHp(Config, 1) >= 100, "never under 100")
		check(
			has(SV .. "HqService.luau", "local hp = HqRules.bossSimHp(Config, v.hero.level)"),
			"the sim's health"
		)
		check(
			has(SV .. "HqService.luau", "bossSimHp = HqRules.bossSimHp(Config, hero.level)"),
			"the HUD row's number"
		)
		check(has("src/client/Ui/HqHud.luau", "s.bossSimHp or H.bossSim.hp"), "HqHud reads it")
	end)

	test("Polish pass 24 #11: heals and shields in a PvP fight keep the fight's damage scale", function()
		local H, F = SV .. "HeroService.luau", SV .. "FlagService.luau"
		check(
			has(
				H,
				"if not raw and HeroService.pvpHealScale then\n\t\tamount *= HeroService.pvpHealScale(hero)"
			),
			"heals"
		)
		check(has(H, 'if kind == "shield" and HeroService.pvpHealScale then'), "shields")
		check(
			has(F, "if hero.player and FlagService.flagged(hero) and FlagService.inPvpCombat(hero) then")
				and has(F, "return PvpRules.damageScale(Config, hero.level)"),
			"only flagged heroes in a PvP fight"
		)
		check(
			has(SV .. "CombatService.luau", "HeroService.heal(hero, heal, true)"),
			"a drain off a PvP hit is not cut twice"
		)
		check(
			has(SV .. "TimeService.luau", "HeroService.heal(hero, target - hero.health, true)"),
			"nor Rewind"
		)
		-- a typical heal's worth against a typical fight: about the same share it was against the opener before
		local s = PvpRules.damageScale(Config, 30)
		check(s > 0.1 and s < 0.35, "the scale at 30 (" .. s .. ")")
	end)

	---------------------------------------------------------------------------
	-- phones
	---------------------------------------------------------------------------
	test("Polish pass 24 #10: every PvP prompt has a touch button", function()
		local H = "src/client/Ui/PvpHud.luau"
		for _, label in { '"LEAVE"', '"REVIVE"', '"GIVE UP"', '"REMATCH"' } do
			check(has(H, label), "PvpHud draws " .. label)
		end
		check(has(H, "Activated:Connect"), "buttons answer taps")
	end)
end
