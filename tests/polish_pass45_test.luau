-- The forty-fifth polish pass (2026-11-27): the first hour as a brand-new hero, from the combat and rules side, after
-- all the balance passes. No new feature, no save change (ProfileSchema untouched). #0 is a small pure sim on the real
-- rules, for each of the 5 archetypes and a sample of power paths:
--   (a) the prologue's fight and the starter kits at levels 1, 3 and 5 (tests/first30_sim.luau's Sim.dps on the two
--       starter skills with no gear): damage a second on one robot and a crowd, seconds to crack the prologue's Skylance
--       (Formulas.enemyHealth x opening.fight.hpMult, cracked at half) and to beat one Burglar Bot, Brute Bot and Crane
--       Trooper; seconds of fighting Skylance alone to fill a first Awakening (Awakening.gain's hit rows)
--   (b) the prologue's three boss script moves against pass 27 and 33's phone rule (0.45 s to react, out at a run of
--       20; pass 33's table never read them: they sit under opening.boss.attacks with no shape)
--   (c) the first street robots: seconds a squad of four (pass 27's 30 s EnemySim walk on Formulas.enemyDamage's line)
--       takes to down a gearless level 1, 3 and 5 of the frailest archetype, against the seconds the weakest and the
--       median starter kit takes to clear it; the same squad at the farmland's and the coast's floors (12 and 20)
--   (d) every incident a level 1, 3 and 5 can get, alone with the weakest starter kit, against its time limit
--   (e) the first world boss: the boss a new account's 6-minute promise brings (its arena's distance from the plaza
--       and its area's floor) for each turn of Config.Boss.order, before > after; a boss hit's share of a new hero's
--       health by levels under it (BossMath.newHeroHit); a level 3 to 12's contribution tier beside five at the boss level
--   (f) incident spawns round heroes standing in a live boss's arena (IncidentSpots.find on the real map, as the
--       spawner places them): the share inside the arena plus Incidents.spawner.bossPad, before > after
--   (g) a level 40's nemesis ambush (its ring and its body) on a level 3 walking past: seconds to down it
--   (h) moving at level 1: each mobility pick's top speed at rank 0 against a friend's at rank 5 (MoveRanks.speeds)
--   (i) PvP: no hero under Pvp.minLevel is ever flagged or forced in the Crater; the first Downed's solo count
-- The rest are focused checks on each fix. The list is notes/Polish Pass.md ("Forty-fifth pass"); the Studio checks are
-- notes/Tasks.md 4200-4249. Called from tests/run.luau:
--   require("./polish_pass45_test")({ test = test, check = check, Config = Config, world = world })
-- ONLY="Polish pass 45" runs just these (FIRST_HOUR_REPORT=1 prints the tables).

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local Formulas = require("../src/shared/Formulas")
	local EnemySim = require("../src/shared/EnemySim")
	local BossMath = require("../src/shared/BossMath")
	local PvpRules = require("../src/shared/PvpRules")
	local MoveRanks = require("../src/shared/MoveRanks")
	local ZoneLevel = require("../src/shared/ZoneLevel")
	local IncidentSpots = require("../src/shared/IncidentSpots")
	local WorldMap = require("../src/shared/WorldMap")
	local AbilityRules = require("../src/shared/AbilityRules")
	local Rng = require("../src/shared/Rng")
	local BSim = require("./balance_sim")
	local F30 = require("./first30_sim")
	local report = process.env.FIRST_HOUR_REPORT == "1"
	local E = Config.Enemies
	local S = E.scale
	local B = Config.Boss
	local O = Config.Story.opening
	local TG = E.telegraph
	local GAP = Config.Incidents.newHero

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
	local SV = "src/server/Services/"
	local world: any = nil
	local function theWorld(): any
		if not world then
			world = T.world or WorldMap.build(Config, 202647)
		end
		return world
	end
	local function median(list: { number }): number
		return BSim.median(list)
	end

	---------------------------------------------------------------------------
	-- the hero's side: a starter kit with no gear (first30_sim) and its health
	---------------------------------------------------------------------------
	local kitCache: { [string]: { number } } = {}
	local function kit(set: string, level: number): (number, number)
		local key = set .. ":" .. level
		local c = kitCache[key]
		if not c then
			local st = {
				set = set,
				level = level,
				worn = {},
				rank = 1,
				learned = table.clone(Config.Abilities.starter[set]),
			}
			c = { F30.dps(Config, st), F30.dps(Config, st, true) }
			kitCache[key] = c
		end
		return c[1], c[2]
	end
	local function classOf(set: string): string
		return AbilityRules.archetypeOf(Config, set) :: string
	end
	local function hpOf(set: string, level: number): number
		return Formulas.health(Config, level, 0, classOf(set))
	end
	local SAMPLE = { "Reality", "Time", "Gunslinger", "Volt", "Titan", "Morph", "Blade" }

	---------------------------------------------------------------------------
	-- the robots' side: pass 27's 30 s walk at level 20, scaled on the damage line
	---------------------------------------------------------------------------
	local dpsCache: { [string]: number } = {}
	local function dps20(kind: string): number
		if dpsCache[kind] then
			return dpsCache[kind]
		end
		local cfg = E[kind]
		local sim = EnemySim.new(Config, {
			heightAt = function(): number
				return 0
			end,
			water = function(): boolean
				return false
			end,
		})
		local y0 = if cfg.ai == "flyer" then 30 else 0
		local ok, e = pcall(EnemySim.spawn, sim, kind, 0, y0, 0, 20)
		local total = 0
		if ok and e then
			local dist = if cfg.ai == "sniper" then 80 else 30
			local h = { id = 1, x = 0, y = 3, z = -dist, alive = true, lx = 0, lz = 1 }
			local t = 0
			while t < 30 do
				t += 0.1
				EnemySim.step(sim, t, { h })
				for _, ev in EnemySim.drainEvents(sim) do
					if ev.k == "hit" and ev.hero == 1 then
						total += ev.damage
					end
				end
			end
		end
		dpsCache[kind] = total / 30
		return dpsCache[kind]
	end
	local function robotDps(kind: string, level: number, heroLevel: number, gap: any?): number
		local d = dps20(kind) * (S.dmgBase + S.dmgPerLevel * level) / (S.dmgBase + S.dmgPerLevel * 20)
		return Formulas.gapDamage(Config, d, level, heroLevel, gap)
	end
	local SQUAD = { "BurglarBot", "BurglarBot", "SparkDrone", "BruteBot" }
	-- seconds the squad takes to down a hero with hp, robots falling one by one as the hero clears them
	local function squadFight(hp: number, d: number, level: number, heroLevel: number): (number, number)
		local alive = {}
		for _, k in SQUAD do
			table.insert(alive, { kind = k, hp = Formulas.enemyHealth(Config, k, level) })
		end
		local t, taken, step = 0, 0, 0.1
		while t < 300 and #alive > 0 and taken < hp do
			t += step
			for _, r in alive do
				taken += robotDps(r.kind, level, heroLevel) * step
			end
			alive[1].hp -= d * step
			if alive[1].hp <= 0 then
				table.remove(alive, 1)
				t += F30.RETARGET
			end
		end
		local cleared = #alive == 0
		-- seconds to down (math.huge when it cleared first), seconds it fought
		return if cleared then math.huge else t, t
	end

	---------------------------------------------------------------------------
	-- #0 the sim
	---------------------------------------------------------------------------
	test("Polish pass 45 #0a: the prologue's fight and the starter kits at levels 1, 3 and 5", function()
		local crack = Formulas.enemyHealth(Config, O.fight.fake, 1) * O.fight.hpMult * 0.5
		local lines = {}
		local byClass: { [string]: { number } } = {}
		local worstSky, worstSet = 0, ""
		local A = Config.Abilities.awakening
		for _, level in { 1, 3, 5 } do
			for _, set in Config.Abilities.sets do
				local d, dc = kit(set, level)
				local sky = Formulas.enemyHealth(Config, O.fight.fake, level) * O.fight.hpMult * 0.5 / d
				if level == 1 then
					byClass[classOf(set)] = byClass[classOf(set)] or {}
					table.insert(byClass[classOf(set)], d)
					if sky > worstSky then
						worstSky, worstSet = sky, set
					end
				end
				-- every starter kit cracks the prologue's Skylance well inside its stuck timer and beats a street robot
				check(
					sky < O.stuck.fight * 0.25,
					string.format("%s L%d: Skylance cracks in %.1f s", set, level, sky)
				)
				local burglar = Formulas.enemyHealth(Config, "BurglarBot", level) / d
				check(burglar <= 3, string.format("%s L%d: a Burglar Bot in %.1f s", set, level, burglar))
				check(dc >= d * 0.9, set .. ": a crowd is never worse than one robot")
				if table.find(SAMPLE, set) then
					-- seconds of fighting Skylance alone to a first Awakening (its basic and starters on their cooldowns)
					local _, _, basic = BSim.rows(Config, set)
					local rate = (A.gain.basicHit / math.max(0.25, basic.cd)) * F30.UPTIME
					for _, id in Config.Abilities.starter[set] do
						local row = Config.Abilities.list[id]
						if (row.coeff or 0) > 0 then
							rate += A.gain.skillHit / math.max(1, row.cd) * F30.UPTIME
						end
					end
					table.insert(
						lines,
						string.format(
							"| %s (%s) | %d | %.0f | %.0f | %.1f s | %.1f / %.1f / %.1f s | %.0f s |",
							set,
							classOf(set),
							level,
							d,
							dc,
							sky,
							burglar,
							Formulas.enemyHealth(Config, "BruteBot", level) / d,
							Formulas.enemyHealth(Config, "SparkDrone", level) / d,
							A.max / rate
						)
					)
				end
			end
		end
		check(
			crack > 500,
			"the prologue's Skylance cracks at half of its health (" .. math.floor(crack) .. ")"
		)
		check(worstSky < 25, string.format("the slowest crack (%s) %.1f s", worstSet, worstSky))
		if report then
			print("\nPass 45 starter kits (no gear; damage a second on one robot / a crowd; seconds):")
			print(
				"| Path | Level | One | Crowd | Skylance cracks | Burglar / Brute / Crane Trooper | Awakening on Skylance |"
			)
			for _, l in lines do
				print(l)
			end
			local names = {}
			for c in byClass do
				table.insert(names, c)
			end
			table.sort(names)
			for _, c in names do
				local list = byClass[c]
				table.sort(list)
				print(
					string.format(
						"%s at level 1: %d paths, %.0f to %.0f a second (median %.0f)",
						c,
						#list,
						list[1],
						list[#list],
						median(list)
					)
				)
			end
		end
	end)

	test(
		"Polish pass 45 #0b: the prologue's boss script moves give a phone player time to get out",
		function()
			local K = O.boss
			local A = K.attacks
			local STORY_STAND = 5 -- pass 33's: a story boss is a robot (radius 3 or so, Enemies.melee.reach 2)
			local rows = {
				{ "dash", A.dash.warn, A.dash.width / 2 },
				{ "dash (phase 3)", A.dash.warnFast, A.dash.width / 2 },
				{ "rain", A.rain.warn, A.rain.r },
				{ "cyclone", A.cyclone.warn, A.cyclone.r - STORY_STAND },
			}
			for _, r in rows do
				local need = TG.react + math.max(0, r[3]) / TG.run
				local spare = r[2] - need
				check(spare >= -1e-9, string.format("the prologue's %s: %.2f s to spare", r[1], spare))
				if report then
					print(
						string.format(
							"prologue %-15s warn %.2f need %.2f spare %.2f",
							r[1],
							r[2],
							need,
							spare
						)
					)
				end
			end
			-- the fight never defeats its hero, and the script's hits stay small
			for _, key in { "dash", "rain", "cyclone" } do
				check(A[key].hurt <= 0.1, key .. " takes a tenth of health at most")
			end
		end
	)

	test("Polish pass 45 #0c: the first street robots against a new hero at levels 1 to 5", function()
		local lines = {}
		local frail = "Reality" -- a Mystic: the frailest archetype's health, and the weakest starter kit
		for _, level in { 1, 3, 5 } do
			local weakD = math.huge
			local all = {}
			for _, set in Config.Abilities.sets do
				local d = kit(set, level)
				weakD = math.min(weakD, d)
				table.insert(all, d)
			end
			local medD = median(all)
			local hp = hpOf(frail, level)
			-- the squad does not stand still for the hero: 80% uptime
			local downW, foughtW = squadFight(hp, weakD * F30.UPTIME, level, level)
			local _, foughtM = squadFight(hp, medD * F30.UPTIME, level, level)
			local solo = 0
			for _, k in SQUAD do
				solo += robotDps(k, level, level)
			end
			check(
				downW == math.huge,
				string.format("level %d: the weakest kit clears a squad of 4 before it is downed", level)
			)
			check(
				hp / solo >= 12,
				string.format("level %d: a squad of 4 needs %.0f s to down it", level, hp / solo)
			)
			local high = {}
			for _, floor in { 12, 20 } do
				local d12 = squadFight(hp, medD * F30.UPTIME, floor, level)
				local s12 = 0
				for _, k in SQUAD do
					s12 += robotDps(k, floor, level)
				end
				table.insert(
					high,
					string.format(
						"floor %d: down in %.0f s%s",
						floor,
						hp / s12,
						if d12 == math.huge then ", the median kit clears it" else ", downed before it clears"
					)
				)
			end
			table.insert(
				lines,
				string.format(
					"| %d | %d | %.0f s | %.0f s (weakest) / %.0f s (median) | %s |",
					level,
					hp,
					hp / solo,
					foughtW,
					foughtM,
					table.concat(high, "; ")
				)
			)
			check(foughtM <= foughtW, "the median kit is quicker")
		end
		if report then
			print(
				"\nPass 45 the first street robots (a squad of 2 Burglar Bots, a Crane Trooper and a Brute Bot):"
			)
			print(
				"| Level | Frailest health | Squad downs it standing | Hero clears it | At a higher floor (median kit) |"
			)
			for _, l in lines do
				print(l)
			end
		end
	end)

	test("Polish pass 45 #0d: every incident a new hero gets, alone with the weakest starter kit", function()
		local lines = {}
		for _, level in { 1, 3, 5 } do
			local weak, weakSet = math.huge, ""
			for _, set in Config.Abilities.sets do
				local d = kit(set, level)
				if d < weak then
					weak, weakSet = d, set
				end
			end
			local worst, worstT, n = 0, "", 0
			for _, side in { "hero", "villain" } do
				for _, tid in F30.templates(Config, level, side) do
					local r = F30.incident(Config, tid, level, side, weak * F30.UPTIME, 45)
					n += 1
					local share = r.t / r.limit
					if share > worst then
						worst, worstT = share, tid
					end
				end
			end
			check(n >= 6, string.format("level %d: %d templates", level, n))
			check(
				worst <= 0.8,
				string.format("level %d: %s takes %.0f%% of its time", level, worstT, worst * 100)
			)
			table.insert(
				lines,
				string.format(
					"level %d (%s): %d templates, the slowest %s at %.0f%%",
					level,
					weakSet,
					n,
					worstT,
					worst * 100
				)
			)
		end
		if report then
			print("\nPass 45 incidents alone with the weakest starter kit:")
			for _, l in lines do
				print(l)
			end
		end
	end)

	-- the arenas on the real map: each boss's (x, z)
	local function arenaXZ(id: string): (number, number)
		local w = theWorld()
		local def = B.bosses[id]
		local x, _, z = WorldMap.bossArena(Config, w, id)
		if x and z then
			return x, z
		end
		if def.arena == "OldQuarry" then
			for _, lm in w.landmarks do
				if lm.id == "OldQuarry" then
					return lm.centre.x, lm.centre.z
				end
			end
		elseif def.arena == "trench" then
			return Config.Deep.trench.arena.x, Config.Deep.trench.arena.z
		end
		-- Rustjaw on the street before the plaza (BossService.findArenas)
		local bt = w.downtown.beacon
		local pitch = Config.City.downtown.block + Config.City.downtown.street
		return bt.x, bt.z + pitch * 0.6
	end
	local function plazaDist(id: string): number
		local bt = theWorld().downtown.beacon
		local x, z = arenaXZ(id)
		return math.sqrt((x - bt.x) ^ 2 + (z - bt.z) ^ 2)
	end
	local function floorOf(id: string): number
		local def = B.bosses[id]
		if def.arena == "trench" then
			return Config.Deep.zoneFloor.trench
		end
		local x, z = arenaXZ(id)
		return ZoneLevel.floorAt(Config, x, z, theWorld().tiles)
	end

	test("Polish pass 45 #0e: the first world boss a new hero sees, its hits and its pay", function()
		local o = B.order
		local farBefore, farAfter, worstBefore, worstAfter = 0, 0, 0, 0
		local lines = {}
		for turn = 0, #o - 1 do
			local before = BossMath.nextInOrder(Config, turn)
			local after = BossMath.firstNear(Config, turn, plazaDist) or before
			local db, da = plazaDist(before), plazaDist(after)
			if db > B.schedule.firstNear then
				farBefore += 1
			end
			if da > B.schedule.firstNear then
				farAfter += 1
			end
			worstBefore = math.max(worstBefore, db)
			worstAfter = math.max(worstAfter, da)
			table.insert(
				lines,
				string.format(
					"| %d | %s, %.0f studs, floor %d | %s, %.0f studs, floor %d |",
					turn,
					before,
					db,
					floorOf(before),
					after,
					da,
					floorOf(after)
				)
			)
			check(floorOf(after) <= 5, after .. ": the first boss fights among the new hero's own robots")
		end
		check(farBefore >= 3, "the finding: 3 of the 7 turns brought a far first boss (" .. farBefore .. ")")
		check(farAfter == 0, "after: every first boss fights near the plaza")
		-- hits: a big boss hit (coeff 2.0) as a share of a gearless new hero's health, by levels under the boss
		local function hit(L: number, c: number): number
			return (B.scale.dmgBase + B.scale.dmgPerLevel * L) * c
		end
		local hits = {}
		for _, bl in { 10, 15, 30 } do
			local row = {}
			for _, g in { 0, 4, 7, 8, 12 } do
				local hl = bl - g
				if hl >= 1 then
					local _, hp = BSim.typical(Config, hl)
					local share = BossMath.newHeroHit(Config, hit(bl, 2.0), hl, bl, hp) / hp
					check(
						share <= 0.34,
						string.format("boss %d, hero %d: %.0f%% a big hit", bl, hl, share * 100)
					)
					table.insert(row, string.format("%d under %.0f%%", g, share * 100))
				end
			end
			table.insert(hits, string.format("boss level %d: %s", bl, table.concat(row, ", ")))
		end
		-- pay: a new hero's tier beside five at the boss level (their damage, the objectives a little)
		local tiers = {}
		for _, pair in { { 3, 10 }, { 5, 15 }, { 5, 30 }, { 8, 30 }, { 12, 30 } } do
			local lo, hi = pair[1], pair[2]
			local led = {}
			local dh = BSim.typical(Config, hi)
			local dl = BSim.typical(Config, lo)
			for i = 1, 5 do
				led[i] = { damage = dh * (0.9 + i * 0.04), support = 0, objectives = 1 }
			end
			led[6] = { damage = dl, support = 0, objectives = 0.3 }
			local t = BossMath.tiers(Config, BossMath.scores(Config, led))
			check(BossMath.tookPart(t[6]), string.format("a level %d at a level %d boss is paid", lo, hi))
			check(
				t[6] ~= "floor",
				string.format("a level %d at a level %d boss rolls its drop (tier %s)", lo, hi, t[6])
			)
			table.insert(tiers, string.format("level %d at %d: %s", lo, hi, t[6]))
		end
		if report then
			print("\nPass 45 the first world boss (the promise's boss by turn; before > after):")
			print("| Turn | Before | After |")
			for _, l in lines do
				print(l)
			end
			print(string.format("farthest %.0f > %.0f studs", worstBefore, worstAfter))
			for _, l in hits do
				print(l)
			end
			print("tiers: " .. table.concat(tiers, "; "))
		end
	end)

	test("Polish pass 45 #0f: incident spawns round heroes fighting a world boss", function()
		local w = theWorld()
		local pad = Config.Incidents.spawner.bossPad
		local SP = Config.Incidents.spawner
		local rng = Rng.new(4545)
		local lines = {}
		local totalIn, total = 0, 0
		for _, id in B.order do
			if B.bosses[id].arena ~= "trench" then
				local ax, az = arenaXZ(id)
				local r = B.bosses[id].arenaRadius
				local arenas = { { x = ax, z = az, r = r } }
				local inside, n, kept = 0, 0, 0
				for _ = 1, 60 do
					local a, d = rng:range(0, math.pi * 2), rng:range(0, r * 0.8)
					local hx, hz = ax + math.cos(a) * d, az + math.sin(a) * d
					local s = IncidentSpots.find(Config, w, "street", hx, hz, SP.minDistance, SP.radius, rng)
					if s then
						n += 1
						if BossMath.inArenas(arenas, s.x, s.z, pad) then
							inside += 1
						else
							kept += 1
						end
					end
				end
				if n > 0 then
					totalIn += inside
					total += n
					table.insert(
						lines,
						string.format(
							"%s: %.0f%% of spawns in the fight > 0%% (%d of %d spots still clear)",
							id,
							inside / n * 100,
							kept,
							n
						)
					)
				end
			end
		end
		check(total >= 100, "spots sampled (" .. total .. ")")
		check(
			totalIn / total >= 0.3,
			string.format("the finding: %.0f%% came down in the fight", totalIn / total * 100)
		)
		if report then
			print("\nPass 45 incident spawns round heroes at a live boss (arena + " .. pad .. "):")
			for _, l in lines do
				print(l)
			end
		end
	end)

	test("Polish pass 45 #0g: a level 40's nemesis ambush on a level 3 walking past", function()
		local N = Config.Nemesis
		local lines = {}
		for _, pair in { { 3, 40 }, { 5, 25 }, { 8, 30 } } do
			local lo, hi = pair[1], pair[2]
			local _, hp = BSim.typical(Config, lo)
			local rule = { gap = GAP.gap, floor = ZoneLevel.floor(Config, "hub") }
			local before, after = 0, 0
			for _, k in N.ambush.kinds do
				before += robotDps(k, hi, lo) * N.ambush.robots / #N.ambush.kinds
				after += robotDps(k, hi, lo, rule) * N.ambush.robots / #N.ambush.kinds
			end
			before += robotDps(N.body, hi, lo)
			after += robotDps(N.body, hi, lo, rule)
			local own = 0
			for _, k in N.ambush.kinds do
				own += robotDps(k, lo, lo) * N.ambush.robots / #N.ambush.kinds
			end
			own += robotDps(N.body, lo, lo)
			check(hp / before < hp / own * 0.5, "the finding: in full it downs the passer-by twice as fast")
			check(
				hp / after >= hp / own * 0.6,
				string.format("after: %.0f s (its own level's %.0f)", hp / after, hp / own)
			)
			-- the owner meets it as before
			local _, hpHi = BSim.typical(Config, hi)
			check(
				math.abs(robotDps(N.body, hi, hi, rule) - robotDps(N.body, hi, hi)) < 1e-9,
				"its owner takes its hits as before"
			)
			table.insert(
				lines,
				string.format(
					"a level %d by a level %d's ambush: downed in %.0f > %.0f s (its own level's %.0f; the owner %.0f)",
					lo,
					hi,
					hp / before,
					hp / after,
					hp / own,
					hpHi / robotDps(N.body, hi, hi)
				)
			)
		end
		if report then
			print("\nPass 45 nemesis ambushes on a passer-by:")
			for _, l in lines do
				print(l)
			end
		end
	end)

	test("Polish pass 45 #0h: moving at level 1, and PvP and the Downed for a new hero", function()
		local M = Config.Move
		local lines = {}
		for _, pick in M.mobilityOrder do
			local function top(rank: number): number
				local most = 0
				for _, v in MoveRanks.speeds(MoveRanks.config(M, pick, rank), pick) do
					most = math.max(most, v)
				end
				return most
			end
			local r0, r5 = top(0), top(MoveRanks.max(M, pick))
			check(r0 >= r5 * 0.7, string.format("%s: rank 0 %.0f of rank 5 %.0f", pick, r0, r5))
			check(r0 >= M.sprint.speed * 1.5, pick .. ": a new hero's pick beats a plain sprint")
			table.insert(lines, string.format("%s %.0f > %.0f (%.0f%%)", pick, r0, r5, r0 / r5 * 100))
		end
		-- PvP: under level 10 never flagged, never forced in the Crater however long it stays
		local P = Config.Pvp
		for level = 1, P.minLevel - 1 do
			local f = PvpRules.newFlag()
			local ok = PvpRules.canSet(Config, f, true, { level = level, safe = false, now = 100 })
			check(not ok, "level " .. level .. ": no flag")
			for t = 0, 60 do
				PvpRules.craterStep(Config, f, true, level, t)
			end
			check(not PvpRules.flagged(Config, f, level), "level " .. level .. ": never forced in the Crater")
		end
		-- the first Downed, solo in the city: the 4 s count with nobody near (pass 38)
		local ends = PvpRules.downEnds(Config, 0, 0, false, nil)
		check(ends <= P.downed.soloTime + 1e-9, "a solo new hero waits " .. ends .. " s Downed")
		if report then
			print("\nPass 45 mobility top speed at rank 0 > rank 5: " .. table.concat(lines, "; "))
			print(string.format("PvP from level %d; the first solo Downed %.0f s", P.minLevel, ends))
		end
	end)

	---------------------------------------------------------------------------
	-- the fixes
	---------------------------------------------------------------------------
	test(
		"Polish pass 45 #1: a new account's promised first boss fights near the plaza, its turn kept",
		function()
			local near = function(id: string): number
				return if id == "RustjawPrime" or id == "StormColossus" then 100 else 5000
			end
			-- the next is near: no change
			check(BossMath.firstNear(Config, 0, near) == nil, "Rustjaw next: kept")
			-- the next is far: the first near one after it
			check(
				BossMath.firstNear(Config, 1, near) == "StormColossus",
				"the Maw next: the Storm Colossus comes first"
			)
			check(BossMath.firstNear(Config, 4, near) == "RustjawPrime", "round the order")
			check(BossMath.firstNear(Config, 1, function()
				return 5000
			end) == nil, "none near: as before")
			local C = table.clone(Config)
			C.Boss = table.clone(Config.Boss)
			C.Boss.schedule = table.clone(Config.Boss.schedule)
			C.Boss.schedule.firstNear = nil
			check(BossMath.firstNear(C, 1, near) == nil, "no firstNear: off")
			local BS = SV .. "BossService.luau"
			check(
				has(BS, "return firstOverride or BossMath.nextInOrder(Config, turn)"),
				"the next boss reads the override"
			)
			check(
				has(BS, "firstOverride = nil -- (polish pass 45)"),
				"begin keeps the turn for a promised boss"
			)
			check(has(BS, "startAt - now <= SCHED.banner"), "chosen only before the banner")
			local _, n = string.gsub(src(BS), "promise%(now%)", "")
			local _, m = string.gsub(src(BS), "promise%(os%.clock%(%)%)", "")
			check(n + m >= 3, "every promise picks the boss (" .. (n + m) .. ")")
			check(
				not has(BS, "startAt = BossMath.clampForNewPlayer(Config, startAt, os.clock())"),
				"no bare clamp left"
			)
		end
	)

	test("Polish pass 45 #2: no incident spawns and no event centres in a live boss's arena", function()
		local arenas = { { x = 0, z = 0, r = 200 } }
		check(BossMath.inArenas(arenas, 150, 150, 60), "inside the arena")
		check(BossMath.inArenas(arenas, 250, 0, 60), "inside the pad")
		check(not BossMath.inArenas(arenas, 270, 0, 60), "past the pad")
		check(not BossMath.inArenas(nil, 0, 0, 60), "no fight: nothing")
		check(not BossMath.inArenas({}, 0, 0, 60), "no fight: nothing")
		check(Config.Incidents.spawner.bossPad == 60, "the pad")
		check(has(SV .. "IncidentService.luau", "S.bossPad or 0"), "incident spawns")
		check(has(SV .. "EventService.luau", "and not BossMath.inArenas("), "event anchors")
		check(
			has(SV .. "BossService.luau", "EnemyService.bossArenas = function()"),
			"BossService names the live arena"
		)
	end)

	test(
		"Polish pass 45 #3: a nemesis ambush fights a hero far under its owner as 4 levels over it",
		function()
			local NS = SV .. "NemesisService.luau"
			check(has(NS, "local function gapTag(e: Enc, id: number, at: Vector3)"), "the tag")
			local _, n = string.gsub(src(NS), "gapTag%(e, id, at%)", "")
			check(n >= 2, "its ring, summons, drones and body (" .. n .. ")")
			check(has(NS, "local hit = Formulas.gapDamage("), "its signatures")
			-- the rule: level 40 on a level 3 as level 7; the owner and a squadmate near it as before
			local rule = { gap = GAP.gap, floor = 1 }
			check(Formulas.gapLevel(40, 3, rule) == 7, "as level 7")
			check(Formulas.gapLevel(40, 38, rule) == nil, "near its level: as before")
			check(Formulas.gapLevel(40, 3, { gap = GAP.gap, floor = 20 }) == 20, "never under the zone floor")
			local d = Formulas.gapDamage(Config, 100, 40, 3, rule)
			check(d < 30, string.format("a 100 hit lands as %.0f", d))
		end
	)
end
