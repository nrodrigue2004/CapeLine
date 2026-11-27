-- The forty-first polish pass (2026-11-27): Awakening, forms, team-up combos and supers re-checked after the balance and
-- feel passes that came after pass 17 (22 and 23 the robot curve, 24 PvP compression and the hit cap, 27 robot
-- toughness, 33 boss damage and telegraphs, 37 destruction, 38 Downed, 39 gear perks). No new feature, no save change
-- (ProfileSchema untouched).
-- #0 is a small pure sim of the meter and the super as a player lives them (MeterSim below): the typical builds of the
-- power path balance sim (tests/balance_sim.luau: every path's best loadout, its casts a second with no Awakening, the
-- targets each cast reaches), the real meter rules (Shared.Awakening.gain's first target in full and the rest at half,
-- kills, the hurt gain on the health a hit took) and four kinds of play at levels 5, 15, 30 and 40: a street robot
-- squad, the incident loop (tests/openworld_sim.luau's 30 minutes: the templates the hero meets and their robots,
-- objects and fight seconds), a world boss (BossMath's health, pass 33's big hits) and a PvP duel (tests/pvp_sim.luau).
-- Read: seconds of fighting to fill the meter and minutes between Awakenings, supers a fight, a super's share of a
-- boss and the robots it clears, a super's share of a flagged hero (the 40% hit cap), the forms' uptime, the combos a
-- squad makes, and the meter farms (training dummies, the HQ boss sim, allies, PvP friends, safe zones).
-- The list is notes/Polish Pass.md ("Forty-first pass"); the Studio checks are notes/Tasks.md 4000-4049. Called from
-- tests/run.luau:
--   require("./polish_pass41_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 41" runs just these (AWAKEN_REPORT=1 prints the tables).

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local Awakening = require("../src/shared/Awakening")
	local AbilityRules = require("../src/shared/AbilityRules")
	local Formulas = require("../src/shared/Formulas")
	local BossMath = require("../src/shared/BossMath")
	local Sim = require("./balance_sim")
	local PS = require("./pvp_sim")
	local OW = require("./openworld_sim")
	local Rng = require("../src/shared/Rng")
	local report = process.env.AWAKEN_REPORT == "1"
	local A = Config.Abilities
	local AW = A.awakening

	local cache: { [string]: string } = {}
	local function src(path: string): string
		if not cache[path] then
			cache[path] = fs.readFile(path)
		end
		return cache[path]
	end
	local function has(path: string, text: string): boolean
		return string.find(src(path), text, 1, true) ~= nil
	end
	local _ = has

	---------------------------------------------------------------------------
	-- MeterSim: the meter a second of fighting for a typical build
	---------------------------------------------------------------------------
	local LEVELS = { 5, 15, 30, 40 }
	local UPTIME = OW.UPTIME -- the share of a fight a hero is hitting (0.8, the open-world sim's)
	local BOSS_UPTIME = 0.85
	local SQUAD = 6 -- the balance sim's crowd: a centre robot and five round it
	local STREET = { "BurglarBot", "SparkDrone", "SneakBot", "BruteBot" }
	local ROBOT_DOWN = 60 -- a model: one street robot downs a typical hero in about a minute (pass 27's table)
	local ON_HERO = 0.5 -- a model: about half the robots alive are on this hero and landing
	local BIG_EVERY = 15 -- a model: a boss's big hit lands on a hero every 15 s (pass 33: about 5 to down)
	local DUEL = 2 -- a model: a real duel runs twice pass 24's opener time (misses, blocks, dodges, heals)
	local BIG_HIT = 0.22 -- a boss's big hit, a share of a typical hero's health (pass 33's table)
	local WIN_LOST = 0.6 -- a model: the winner of an even duel ends it with 40% of its health

	-- the Config the cast mix is read from: no Awakening (its casts while awake fill nothing)
	local calm = table.clone(Config)
	calm.Abilities = table.clone(Config.Abilities)
	calm.Abilities.awakening = table.clone(Config.Abilities.awakening)
	calm.Abilities.awakening.max = 1e12

	local function gainOf(aw: any, kind: string, n: number): number
		return (aw.gain[kind] or 0) * (1 + math.max(0, n - 1) * 0.5)
	end
	local function kindOf(slot: string?): string
		return if slot == "basic" then "basicHit" elseif slot == "super" then "superHit" else "skillHit"
	end
	-- one cast's meter calls: { kind, targets, weight } for every hit event (ticks fill once a second, as
	-- CombatService's channels, beams and fields do)
	local function castHits(eff: any, crowd: boolean, out: { any }, weight: number)
		local o = Sim.outcome(calm, eff, crowd)
		local tick = eff.tick or (if eff.channel then 0.25 else 1)
		for _, e in o.events do
			local w = weight
			if e.kind == "tick" then
				w *= math.min(1, tick)
			end
			table.insert(out, { kind = kindOf(e.slot), n = e.hits, w = w })
		end
	end
	local function meterOf(aw: any, hits: { any }): number
		local m = 0
		for _, h in hits do
			m += gainOf(aw, h.kind, h.n) * h.w
		end
		return m
	end

	type Profile = {
		set: string,
		level: number,
		dps: number, -- damage a second, no super, no Awakening
		hits: { any }, -- the meter calls a second (no super)
		super: any?, -- { row, eff }
		superCd: number,
		superHits: { any }, -- one super's meter calls
		superDmg: number, -- one super's damage (all its hits), plain
		superPer: number, -- one super's damage on each target it reaches
		superN: number, -- targets one super reaches
		hero: any,
	}
	local profiles: { [string]: Profile } = {}
	local function profile(set: string, L: number, crowd: boolean): Profile
		local key = set .. ":" .. L .. ":" .. tostring(crowd)
		if profiles[key] then
			return profiles[key]
		end
		local hero = Sim.hero(calm, set, L)
		local seconds = 60
		local dps, ids, log = Sim.bestDamage(calm, hero, crowd, seconds, true)
		local rows = {}
		for _, id in ids do
			table.insert(rows, A.list[id])
		end
		local hits = {}
		for _, entry in Sim.withMods(calm, hero, rows, crowd) do
			local casts = log.casts[entry.row.id] or 0
			if casts > 0 then
				castHits(entry.eff, crowd, hits, casts / seconds)
			end
		end
		local _, _, basicRow = Sim.rows(calm, set)
		castHits(AbilityRules.effective(calm, basicRow.id, 1), crowd, hits, log.basic / seconds)
		local p: Profile = {
			set = set,
			level = L,
			dps = dps,
			hits = hits,
			super = nil,
			superCd = math.huge,
			superHits = {},
			superDmg = 0,
			superPer = 0,
			superN = 0,
			hero = hero,
		}
		local sup = Sim.superOf(calm, hero, crowd)
		if sup then
			p.super = sup
			p.superCd = Formulas.cooldown(calm, sup.eff.cd, hero.focus, hero.classId)
			castHits(sup.eff, crowd, p.superHits, 1)
			local o = Sim.outcome(calm, sup.eff, crowd)
			local coeff, n = 0, 0
			for _, e in o.events do
				coeff += e.coeff
				n = math.max(n, e.hits)
			end
			local per = hero.power
				* hero.class.damageMult
				* hero.critMult
				* (Config.Combat.powerDamage.super or 1)
			p.superDmg = coeff * per
			p.superN = n
			p.superPer = if n > 0 then coeff * per / n else 0
		end
		profiles[key] = p
		return p
	end

	local function median(list: { number }): number
		return Sim.median(list)
	end
	local function streetHp(L: number): number
		local s = 0
		for _, k in STREET do
			s += Formulas.enemyHealth(Config, k, L)
		end
		return s / #STREET
	end
	local function robotHurt(aw: any, robots: number): number
		return robots * ON_HERO / ROBOT_DOWN * 100 * aw.gain.hurtPerPct -- meter a second
	end

	-- the typical hero at a level: each path's numbers, the median taken where it is read
	local function each(L: number, crowd: boolean): { Profile }
		local out = {}
		for _, set in A.sets do
			table.insert(out, profile(set, L, crowd))
		end
		return out
	end

	-- (1) a street squad: seconds of fighting a full meter takes, and the squads it takes
	local function squad(aw: any, L: number): (number, number, number)
		local fills, clears, per = {}, {}, {}
		local hp = streetHp(L)
		for _, p in each(L, true) do
			local clear = SQUAD * hp / (p.dps * UPTIME) + SQUAD * OW.RETARGET
			local m = meterOf(aw, p.hits) * UPTIME * clear
				+ SQUAD * aw.gain.kill
				+ robotHurt(aw, SQUAD / 2) * clear
			table.insert(fills, clear * aw.max / m)
			table.insert(clears, clear)
			table.insert(per, m)
		end
		return median(fills), median(clears), median(per)
	end

	-- (2) the incident loop: 30 minutes of incidents (tests/openworld_sim.luau), each step's robots, objects and fight
	-- seconds; minutes of play between Awakenings and the incidents a meter takes
	local loopCache: { [number]: any } = {}
	local function loop(L: number): any
		if loopCache[L] then
			return loopCache[L]
		end
		local r = OW.run(Config, { level = L, n = 1, policy = "incidents", seed = 41 })
		local steps = {}
		local count = 0
		for i, a in r.seq do
			if a.kind == "incident" then
				count += 1
				local inc = OW.incident(Config, a.what, L, 1, "hero", 41 + i)
				for k, step in inc.plan.steps do
					local secs = OW.incStep(Config, step, L, 1, inc.plan.steps[k - 1])
					local robots = 0
					for _, row in step.spawn or {} do
						robots += row.n or 1
					end
					if step.leader then
						robots += 1
					end
					local kind = step.kind
					local crowd = (kind == "defeat" or kind == "nest") and robots > 1
					local fight = robots > 0 or kind == "object" or kind == "unmask" or kind == "leader"
					table.insert(steps, { secs = secs, robots = robots, crowd = crowd, fight = fight })
				end
			end
		end
		loopCache[L] = { steps = steps, count = count, minutes = OW.MINUTES }
		return loopCache[L]
	end
	local function incidents(aw: any, L: number): (number, number)
		local lp = loop(L)
		local crowdM, singleM = {}, {}
		for _, p in each(L, true) do
			table.insert(crowdM, meterOf(aw, p.hits))
		end
		for _, p in each(L, false) do
			table.insert(singleM, meterOf(aw, p.hits))
		end
		local cm, sm = median(crowdM), median(singleM)
		local total = 0
		for _, s in lp.steps do
			if s.fight then
				total += s.secs * UPTIME * (if s.crowd then cm else sm) + s.robots * aw.gain.kill + robotHurt(
					aw,
					math.min(s.robots, SQUAD) / 2
				) * s.secs
			end
		end
		local perMinute = total / lp.minutes
		local perIncident = total / math.max(1, lp.count)
		-- the minutes of play a meter takes, plus the Awakening's own time (it fills nothing)
		return aw.max / perMinute + aw.duration / 60, aw.max / perIncident
	end

	-- (3) a world boss fought by `crowd` heroes of level L: the fight's length, seconds to fill, Awakenings a fight
	local function boss(aw: any, L: number, crowd: number): (number, number, number)
		local fills, dpsList = {}, {}
		for _, p in each(L, false) do
			local rate = meterOf(aw, p.hits) * BOSS_UPTIME + BIG_HIT * 100 * aw.gain.hurtPerPct / BIG_EVERY
			if p.super then
				rate += meterOf(aw, p.superHits) / p.superCd
			end
			table.insert(fills, aw.max / rate)
			table.insert(dpsList, p.dps)
		end
		local hp = BossMath.maxHp(Config, crowd, L, 0)
		local length = hp / (crowd * median(dpsList) * BOSS_UPTIME)
		local fill = median(fills)
		return length, fill, length / (fill + aw.duration)
	end

	-- (4) a PvP duel at L: the median duel's seconds (pass 24's opener time x DUEL), the meter the winner and the loser
	-- end it with (hits, the health each lost, the winner's kill)
	local duelCache: { [number]: number } = {}
	local function duel(aw: any, L: number): (number, number, number)
		if not duelCache[L] then
			local _, med = PS.row(Config, L, L)
			duelCache[L] = med * DUEL
		end
		local secs = duelCache[L]
		local hitM = {}
		for _, p in each(L, false) do
			table.insert(hitM, meterOf(aw, p.hits))
		end
		local hits = median(hitM) * secs * UPTIME
		local winner = hits + WIN_LOST * 100 * aw.gain.hurtPerPct + aw.gain.kill
		local loser = hits + 100 * aw.gain.hurtPerPct
		return secs, math.min(aw.max, winner), math.min(aw.max, loser)
	end

	-- (5) one super at L: its share of a world boss's health (alone and six heroes), plain and Awakened; the robots it
	-- clears from a street squad (its damage on each robot it reaches against a street robot's health)
	local function superBoss(L: number, crowd: number): (number, number)
		local hp = BossMath.maxHp(Config, crowd, L, 0)
		local plain = {}
		for _, p in each(L, false) do
			if p.super then
				table.insert(plain, p.superDmg / hp)
			end
		end
		local m = median(plain)
		return m, m * (1 + AW.superCoeff) * (1 + AW.damage)
	end
	local function superSquad(L: number): (number, number)
		local hp = streetHp(L)
		local shares, cleared = {}, {}
		for _, p in each(L, true) do
			if p.super then
				table.insert(shares, p.superPer / hp)
				table.insert(cleared, if p.superPer >= hp then p.superN else 0)
			end
		end
		return median(shares), median(cleared)
	end

	-- (6) one super on a typical flagged hero of its level (pvp_sim's view: compressed Power, the fight's scale, supers at
	-- Pvp.superMult, Pvp.damage.hitCap on each hit): its share of the target's health, plain and Awakened, the median
	-- and the most of the 28; a share of 1 or more is a one-shot
	local function superPvp(L: number): any
		local C = PS.config(Config)
		local hps = {}
		for _, set in A.sets do
			table.insert(hps, PS.hero(Config, set, L, nil, L).pvpHealth)
		end
		local tgt = median(hps)
		local cap = PS.cap(C, tgt) or math.huge
		local plain, before, after, combo = {}, {}, {}, {}
		local boost = (1 + AW.pvpDamage) * (1 + AW.superCoeff)
		local fam = {}
		for _, row in A.combos.families do
			table.insert(fam, row.coeff)
		end
		local famCoeff = median(fam)
		for _, set in A.sets do
			local h = PS.hero(Config, set, L, nil, L)
			local _, superRow = Sim.rows(C, set)
			if superRow then
				local eff = AbilityRules.effective(C, superRow.id, h.superRank)
				local o = Sim.outcome(C, eff, false)
				local base = h.power * h.class.damageMult * h.critMult * (C.Combat.powerDamage.super or 1)
				local p0, b0, a0 = 0, 0, 0
				for _, e in o.events do
					p0 += math.min(cap, base * e.coeff)
					b0 += math.min(cap, base * e.coeff * boost)
					a0 += math.min(cap, base * e.coeff * boost * Awakening.pvpSuper(Config))
				end
				table.insert(plain, p0 / tgt)
				table.insert(before, b0 / tgt)
				table.insert(after, a0 / tgt)
				-- the combo blast on a third, flagged player: a super's hit in PvP (comboEff `combo`), the median family row
				table.insert(combo, math.min(cap, base * famCoeff * (1 + AW.pvpDamage)) / tgt)
			end
		end
		local function most(list: { number }): number
			local m = 0
			for _, v in list do
				m = math.max(m, v)
			end
			return m
		end
		return {
			plain = median(plain),
			plainMax = most(plain),
			before = median(before),
			beforeMax = most(before),
			after = median(after),
			afterMax = most(after),
			combo = median(combo),
			cap = (PS.cap(C, 1) or 1),
		}
	end

	-- (7) the forms: seconds on against the cooldown at level 30 (Focus from the typical gear)
	local function forms(): { any }
		local out = {}
		local hero = Sim.hero(Config, "Titan", 30)
		for _, id in A.order do
			local row = A.list[id]
			if row.form and row.slot ~= "basic" then
				local cd = Formulas.cooldown(Config, row.cd, hero.focus, hero.classId)
				local dur = row.formDur or row.duration or 0
				table.insert(
					out,
					{ id = id, slot = row.slot, dur = dur, cd = cd, up = math.min(1, dur / cd) }
				)
			end
		end
		return out
	end

	-- (8) the combos a squad of `n` makes in `seconds` of a fight at L: each hero's super on its cooldown (halved when
	-- cast Awakened), fired `react` s after it is ready (0 to 4 s, a player's own pace), or held up to `hold` s for a
	-- partner's super when one is due; two supers within the window pair once. Returns combos a 10 minutes.
	local function combos(L: number, n: number, hold: number, seed: number, window: number?): number
		local cds = {}
		for _, p in each(L, false) do
			if p.super then
				table.insert(cds, p.superCd)
			end
		end
		local cd = median(cds)
		local _, fill = boss(AW, L, n)
		local rng = Rng.new(seed)
		local seconds = 3600
		local readyAt, meterAt, awakeUntil = {}, {}, {}
		for i = 1, n do
			readyAt[i] = rng:range(0, cd)
			meterAt[i] = rng:range(0, fill)
			awakeUntil[i] = -1
		end
		local casts: { { t: number, hero: number } } = {}
		local t = 0
		while t < seconds do
			for i = 1, n do
				if t >= meterAt[i] and t >= awakeUntil[i] then
					awakeUntil[i] = t + AW.duration
					meterAt[i] = t + AW.duration + fill
				end
				if t >= readyAt[i] + rng:range(0, 4) then
					local fire = true
					if hold > 0 then
						-- wait for a partner whose super is due within `hold`, up to `hold` past ready
						local soon = false
						for j = 1, n do
							if j ~= i and readyAt[j] > t and readyAt[j] - t <= hold then
								soon = true
							end
						end
						fire = not soon or t - readyAt[i] >= hold
					end
					if fire then
						table.insert(casts, { t = t, hero = i })
						local c = cd
						if t < awakeUntil[i] then
							c *= AW.superCharge
						end
						readyAt[i] = t + c
					end
				end
			end
			t += 0.5
		end
		local made, used = 0, {}
		for a = 1, #casts do
			if not used[a] then
				for b = a + 1, #casts do
					if casts[b].t - casts[a].t > (window or A.combos.window) then
						break
					end
					if not used[b] and casts[b].hero ~= casts[a].hero then
						used[a], used[b] = true, true
						made += 1
						break
					end
				end
			end
		end
		return made * 600 / seconds
	end

	---------------------------------------------------------------------------
	-- #0 the table
	---------------------------------------------------------------------------
	test(
		"Polish pass 41 #0: the meter, supers and forms as a player lives them (levels 5, 15, 30, 40)",
		function()
			local lines = {}
			local function line(...)
				table.insert(lines, string.format(...))
			end
			line("Meter (seconds of fighting to fill; minutes of play between Awakenings):")
			for _, L in LEVELS do
				local sf, clear, per = squad(AW, L)
				local im, ipm = incidents(AW, L)
				local blen, bfill, bn = boss(AW, L, 6)
				local dsec, win, lose = duel(AW, L)
				line(
					"L%d  squad: %.0f s (a squad %.1f s, %.0f meter)  incidents: %.1f min (%.1f incidents)  boss x6: %.0f s fight, fill %.0f s, %.1f a fight  duel %.0f s: winner %.0f loser %.0f",
					L,
					sf,
					clear,
					per,
					im,
					ipm,
					blen,
					bfill,
					bn,
					dsec,
					win,
					lose
				)
			end
			line(
				"Supers (median of the 28; boss share alone / six heroes, plain > Awakened; a street squad):"
			)
			for _, L in LEVELS do
				if AbilityRules.superUnlocked(Config, L) then
					local a1, b1 = superBoss(L, 1)
					local a6, b6 = superBoss(L, 6)
					local share, cleared = superSquad(L)
					local pv = superPvp(L)
					local cds = {}
					for _, p in each(L, false) do
						table.insert(cds, p.superCd)
					end
					line(
						"L%d  cd %.0f s  boss alone %.1f%% > %.1f%%, x6 %.1f%% > %.1f%%  squad robot %.0f%% of its health, cleared %d  PvP plain %.0f%% (most %.0f%%), Awakened %.0f%% (most %.0f%%) > %.0f%% (most %.0f%%), 2 Awakened supers and a combo on one %.0f%%",
						L,
						median(cds),
						a1 * 100,
						b1 * 100,
						a6 * 100,
						b6 * 100,
						share * 100,
						cleared,
						pv.plain * 100,
						pv.plainMax * 100,
						pv.before * 100,
						pv.beforeMax * 100,
						pv.after * 100,
						pv.afterMax * 100,
						(2 * pv.after + pv.combo) * 100
					)
				end
			end
			line("Forms at level 30 (seconds on / cooldown, uptime):")
			for _, f in forms() do
				line("  %-16s %-5s %4.0f / %4.0f s  %3.0f%%", f.id, f.slot, f.dur, f.cd, f.up * 100)
			end
			line("Combos a 10 minutes in a boss fight (fire when ready / hold 10 s for a partner):")
			for _, L in { 30, 40 } do
				for _, n in { 2, 4 } do
					line(
						"  L%d squad of %d: %.1f / %.1f (a 5 s window: %.1f / %.1f)",
						L,
						n,
						combos(L, n, 0, 41),
						combos(L, n, 10, 41),
						combos(L, n, 0, 41, 5),
						combos(L, n, 10, 41, 5)
					)
				end
			end
			-- NATE TO TUNE preview: a bigger meter (the gains as they are) against the same play
			line(
				"NATE TO TUNE preview, the meter's max (incident minutes / boss Awakenings a fight x6 / squads a meter):"
			)
			for _, max in { 100, 200, 250, 300 } do
				local aw = table.clone(AW)
				aw.max = max
				local row = { string.format("  max %d:", max) }
				for _, L in LEVELS do
					local im = incidents(aw, L)
					local _, _, bn = boss(aw, L, 6)
					local sf, clear = squad(aw, L)
					table.insert(row, string.format("L%d %.1f min, %.1f, %.1f", L, im, bn, sf / clear))
				end
				line("%s", table.concat(row, "  "))
			end
			if report then
				for _, l in lines do
					print(l)
				end
			end
			check(#lines > 0, "the table")
		end
	)

	---------------------------------------------------------------------------
	-- #1 the meter fills only in a real fight
	---------------------------------------------------------------------------
	local SV = "src/server/Services/"
	local CS = SV .. "CombatService.luau"
	-- the text of a function from its header to the next top-level `end`
	local function body(path: string, header: string): string
		local text = src(path)
		local a = string.find(text, header, 1, true)
		if not a then
			return ""
		end
		local b = string.find(text, "\nend\n", a, true)
		return string.sub(text, a, b or #text)
	end
	local function within(text: string, needle: string): boolean
		return string.find(text, needle, 1, true) ~= nil
	end

	test(
		"Polish pass 41 #1: training dummies, the HQ boss sim and Mirror Double copies fill no Awakening",
		function()
			local W = AW.fightWindow
			check(type(W) == "number" and W > 0 and W <= 3, "a short fight window")
			check(not Awakening.fighting(Config, nil, 10), "no real hit yet: nothing")
			check(Awakening.fighting(Config, 10, 10 + W * 0.5), "just after a real hit: it fills")
			check(not Awakening.fighting(Config, 10, 10 + W + 0.1), "long after: nothing")
			-- the server: every meter gain from a hit or kill goes through the fight gate
			local cs = src(CS)
			local calls = 0
			for _ in string.gmatch(cs, "HeroService%.gainMeter%(") do
				calls += 1
			end
			check(calls == 1, "one gainMeter call in CombatService, inside fightMeter (" .. calls .. ")")
			local fm = body(CS, "local function fightMeter(")
			check(
				within(fm, "Awakening.fighting(Config, hero.meterAt, os.clock())"),
				"fightMeter reads the window"
			)
			check(
				within(body(CS, "local function gainFor("), "fightMeter(hero, kind, count)"),
				"gainFor uses it"
			)
			local fc = body(CS, "local function fightCand(")
			for _, needle in { "cand.copy", "cand.hero", "t.fight == true", "t.objective == true" } do
				check(within(fc, needle), "fightCand: " .. needle)
			end
			local ah = body(CS, "local function applyHit(")
			check(
				within(ah, "if fightCand(cand) then"),
				"a robot or target hit opens the window only when real"
			)
			check(within(ah, 'fightMeter(hero, "kill", 1)'), "a kill fills through the gate")
			check(
				within(body(CS, "local function pvpHit("), "hero.meterAt = os.clock()"),
				"a PvP hit is a real fight"
			)
			-- the targets: a site's object is real work; the dummies and the boss sim are not marked
			check(has(SV .. "SiteKit.luau", "objective = true,"), "SiteKit's objects are objectives")
			for _, f in { "HqService.luau", "HallService.luau", "DevService.luau" } do
				check(
					not has(SV .. f, "objective = true") and not has(SV .. f, "fight = true"),
					f .. ": training targets"
				)
			end
			check(has(SV .. "BossService.luau", "fight = true,"), "a boss's parts are a fight")
			-- the dummy farm, before > after (one dummy, the typical build at 30: its single-target hits)
			local rates = {}
			for _, p in each(30, false) do
				table.insert(rates, meterOf(AW, p.hits))
			end
			local fill = AW.max / median(rates)
			check(
				fill < 60,
				string.format("before: a meter at the dummies took %.0f s of M1 and skills", fill)
			)
			if report then
				print(
					string.format(
						"#1 HQ dummies: a meter in %.0f s, %.0f Awakenings an hour (the Awaken 100 badge in %.0f min) > none",
						fill,
						3600 / (fill + AW.duration),
						100 * (fill + AW.duration) / 60
					)
				)
			end
		end
	)

	---------------------------------------------------------------------------
	-- #2 a combo pays only with a real foe near
	---------------------------------------------------------------------------
	test("Polish pass 41 #2: two supers into empty air make no paid combo", function()
		local reach = A.combos.foeReach
		check(reach ~= nil and reach >= A.combos.distance, "a super's reach")
		local function isFoe(c: any): boolean
			return c.foe == true
		end
		local dummy = { x = 5, y = 0, z = 0, foe = false }
		local robot = { x = reach - 5, y = 0, z = 0, foe = true }
		local far = { x = reach + 10, y = 0, z = 0, foe = true }
		check(not Awakening.foeNear(Config, 0, 0, 0, {}, isFoe), "nothing near: no pay")
		check(not Awakening.foeNear(Config, 0, 0, 0, { dummy }, isFoe), "a dummy is no foe")
		check(not Awakening.foeNear(Config, 0, 0, 0, { far }, isFoe), "a robot past a super's reach")
		check(Awakening.foeNear(Config, 0, 0, 0, { dummy, robot }, isFoe), "a robot in reach: it pays")
		local cc = body(CS, "local function comboCheck(")
		local gate =
			string.find(cc, "Awakening.foeNear(Config, mid.X, mid.Y, mid.Z, cands(hero), fightCand)", 1, true)
		local pay = string.find(cc, "comboReward(h, now)", 1, true)
		local blast = string.find(cc, "hitArea(hero, comboEff", 1, true)
		check(gate ~= nil and pay ~= nil and gate < pay, "the reward sits behind the foe check")
		check(blast ~= nil and blast > (pay or 0), "the blast and its look still play")
		-- the farm it closes: two friends trading supers make the hourly cap's 6 combos
		local cds = {}
		for _, p in each(30, false) do
			table.insert(cds, p.superCd)
		end
		local minutes = A.combos.reward.perHour * median(cds) / 60
		local renown = Awakening.comboRenown(Config, 30)
		check(
			minutes < 20,
			string.format("before: 6 paid combos in %.0f minutes of supers into air", minutes)
		)
		if report then
			print(
				string.format(
					"#2 safehouse supers: 6 paid combos in %.0f min, %d Renown each at 30 (%d an hour) > none",
					minutes,
					renown,
					renown * A.combos.reward.perHour
				)
			)
		end
	end)

	---------------------------------------------------------------------------
	-- #3 an Awakened super in PvP at PvP's share of Awakening
	---------------------------------------------------------------------------
	test(
		"Polish pass 41 #3: an Awakened super on a player takes PvP's half of the boost, not all of it",
		function()
			local f = Awakening.pvpSuper(Config)
			local want = (1 + AW.superCoeff * AW.pvpDamage / AW.damage) / (1 + AW.superCoeff)
			check(math.abs(f - want) < 1e-9 and f < 1, string.format("the factor %.3f", f))
			-- an Awakened super's whole boost on a player now matches the Awakening's PvP half
			local boost = (1 + AW.pvpDamage) * (1 + AW.superCoeff) * f
			check(
				math.abs(boost - (1 + AW.pvpDamage) * (1 + AW.superCoeff * AW.pvpDamage / AW.damage)) < 1e-9,
				string.format(
					"Awakened super x%.2f on a player (was x%.2f)",
					boost,
					(1 + AW.pvpDamage) * (1 + AW.superCoeff)
				)
			)
			local ph = body(CS, "local function pvpHit(")
			check(within(ph, "dmg *= Awakening.pvpSuper(Config)"), "pvpHit applies it")
			check(
				within(body(CS, "local function applyHit("), "raw *= Awakening.pvpSuper(Config)"),
				"and on a copy"
			)
			local CastPlan = require("../src/shared/CastPlan")
			local tick = CastPlan.tickEff(
				{ slot = "super", set = "Frost", awakenedSuper = true },
				{ coeff = 1, tick = 1 }
			)
			check(tick.awakenedSuper == true, "a field super's ticks keep the mark")
			-- the PvP sim reads it too, and no super one-shots, Awakened or not
			local C = PS.config(Config)
			check(
				math.abs((1 + C.Abilities.awakening.superCoeff) - (1 + AW.superCoeff) * f) < 1e-9,
				"pvp_sim's view of the boost"
			)
			for _, L in { 30, 40 } do
				local pv = superPvp(L)
				check(
					pv.after < pv.before,
					string.format("L%d Awakened median %.2f < %.2f", L, pv.after, pv.before)
				)
				check(pv.afterMax < 1, string.format("L%d no one-shot (most %.2f)", L, pv.afterMax))
				check(pv.plainMax < 1, string.format("L%d plain most %.2f", L, pv.plainMax))
			end
		end
	)

	---------------------------------------------------------------------------
	-- #4 a skill's form never cuts a super's form short
	---------------------------------------------------------------------------
	local ShiftRules = require("../src/shared/ShiftRules")
	-- the seconds a super's form stays on when the path's form skills are cast on their cooldowns (at a random point
	-- of each when the super goes off), before (a skill's form replaced it) and now
	local function formKept(superId: string, skills: { string }, L: number): (number, number)
		local hero = Sim.hero(Config, A.list[superId].set, L)
		local dur = A.list[superId].formDur or A.list[superId].duration
		local cds = {}
		for _, id in skills do
			table.insert(cds, Formulas.cooldown(Config, A.list[id].cd, hero.focus, hero.classId))
		end
		local rng = Rng.new(41)
		local sum, n = 0, 2000
		for _ = 1, n do
			local first = dur
			for _, cd in cds do
				first = math.min(first, rng:range(0, cd))
			end
			sum += first
		end
		return sum / n, dur
	end

	test("Polish pass 41 #4: Grow, Shrink and the Morph forms leave a running super form on", function()
		local superEff = { slot = "super", form = "chimera" }
		local skillEff = { slot = "skill", form = "prowler" }
		check(ShiftRules.keepsForm(superEff, 10, 5, skillEff), "a skill's form in a super's form: it stays")
		check(
			not ShiftRules.keepsForm(superEff, 10, 11, skillEff),
			"after the super's form ends: the skill's shifts"
		)
		check(
			not ShiftRules.keepsForm(skillEff, 10, 5, { slot = "skill", form = "hawk" }),
			"skill to skill shifts"
		)
		check(
			not ShiftRules.keepsForm(superEff, 10, 5, { slot = "super", form = "titan" }),
			"a new super shifts"
		)
		check(not ShiftRules.keepsForm(nil, nil, 5, skillEff), "no form: it shifts")
		local cs = src(CS)
		local n = 0
		for _ in
			string.gmatch(cs, "ShiftRules%.keepsForm%(hero%.formEff, hero%.formUntil, os%.clock%(%), eff%)")
		do
			n += 1
		end
		check(n == 2, "both form starts (a buff's form and the Morph shift) ask first (" .. n .. ")")
		local cases = {
			{ "TitanForm", { "Grow", "ShrinkDodge" } },
			{ "ChimeraStampede", { "WildWings", "ProwlerShift", "RamhornCharge" } },
		}
		for _, c in cases do
			check(
				A.list[c[1]] and A.list[c[1]].slot == "super" and A.list[c[1]].form ~= nil,
				c[1] .. " is a super form"
			)
			local kept, dur = formKept(c[1], c[2], 30)
			check(kept < dur * 0.8, string.format("%s: before, %.1f of %.0f s kept", c[1], kept, dur))
			if report then
				print(string.format("#4 %s at 30: the form kept %.1f s > %.0f s", c[1], kept, dur))
			end
		end
	end)
end
