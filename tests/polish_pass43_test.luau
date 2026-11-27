-- The forty-third polish pass (2026-11-27): the whole level 1 to 50 power curve as a player lives it, after all the
-- balance passes. No new feature, no save change (ProfileSchema untouched). nate's pace is kept: "Slow levels 10 to 15
-- a bit" (Config.Economy.levels.mid) and the Hero Pass's xpPerTier 2000 are decided.
-- #0 is a small pure sim of the curve (CurveSim below) on the real rules:
--   (a) pacing: minutes of play a level band (1-5, 5-10, 10-15, 15-20, 20-30, 30-40, 40-50) for a casual, a typical and
--       a grinding player (EconomySim's full model, opts.watch: Config.Economy.sim with the player's session and skill)
--       and which activity's Renown carries each band; the first bands also at the real pace (tests/first30_sim.luau's
--       walk, story-first and mixed)
--   (b) the hero as lived: what a player who spends as it goes has at each level (skill ranks, the super, move
--       training from its own Credits and points; worn gear from its own drops, a compact pass 39 loot timeline) against
--       the balance sim's typical hero (tests/balance_sim.luau Sim.typical: the build the robot and boss curve follows)
--   (c) power against the robots and bosses met there: seconds to beat one street robot and to be downed by one (pass
--       42's EnemySim walk on Formulas' curve), a 6-hero world boss's fight, level to level spikes
--   (d) dead zones: the longest stretch with no new ability, gear tier, area or story beat
--   (e) Credits sinks against income at each band (can a player afford what the level opens?), the cap at 50
--   (f) the first 30 minutes (first30_sim: the level reached, the first rank, gear, skill and world boss)
-- The list is notes/Polish Pass.md ("Forty-third pass"); the Studio checks are notes/Tasks.md 4100-4149. Called from
-- tests/run.luau:
--   require("./polish_pass43_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 43" runs just these (CURVE_REPORT=1 prints the tables).

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local Rng = require("../src/shared/Rng")
	local GearMath = require("../src/shared/GearMath")
	local LootTable = require("../src/shared/LootTable")
	local EconomySim = require("../src/shared/EconomySim")
	local BossMath = require("../src/shared/BossMath")
	local Progress = require("../src/shared/Progress")
	local Formulas = require("../src/shared/Formulas")
	local AbilityRules = require("../src/shared/AbilityRules")
	local EnemySim = require("../src/shared/EnemySim")
	local Sim = require("./balance_sim")
	local F30 = require("./first30_sim")
	local report = process.env.CURVE_REPORT == "1"
	local A = Config.Abilities
	local CAP = Config.Stats.levelCap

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
	local function median(list: { number }): number
		return Sim.median(list)
	end

	---------------------------------------------------------------------------
	-- CurveSim (a): the three players on EconomySim's full model
	---------------------------------------------------------------------------
	local BANDS = { { 1, 5 }, { 5, 10 }, { 10, 15 }, { 15, 20 }, { 20, 30 }, { 30, 40 }, { 40, 50 } }
	local function bandOf(level: number): number
		for i, b in BANDS do
			if level < b[2] then
				return i
			end
		end
		return #BANDS + 1 -- the cap
	end
	-- a player: hours a play day (one session) and the play model's skill factor (the activity rate)
	local PLAYERS = {
		{ id = "casual", day = 0.5, skill = { 0.6, 0.8 } },
		{ id = "typical", day = 2, skill = { 0.7, 1.3 } },
		{ id = "grinder", day = 4, skill = { 1.2, 1.4 } },
	}
	local function playerConfig(p: any, base: any?): any
		local c = table.clone(base or Config)
		c.Economy = table.clone(c.Economy)
		c.Economy.sim = table.clone(c.Economy.sim)
		c.Economy.sim.sessionHours = p.day
		c.Economy.sim.skill = p.skill
		return c
	end
	local HEROES = 120
	local HOURS = 220
	local EVENTS = 1.2 -- random events joined a half hour (pass 39's model: one comes every 4 to 6 minutes)

	type Lived = {
		credits: number,
		ranks: { number }, -- the learned skills' ranks (2 starters, slots 3 and 4)
		super: number, -- 0 until learned
		move: number,
		spent: number,
		bonus: number,
		at: { [number]: any }, -- [level] = a copy when first reached
		moveWait: { [number]: number }, -- [rank] = hours from its level to its purchase
		moveOpen: { [number]: number },
		worn: { [number]: any },
		pity: any,
		dust: number,
		drops: number,
		missions: number,
		rng: any,
		hours: number,
		income: { [number]: number }, -- Credits earned in each band
		sinks: { [number]: number }, -- Credits spent on power (ranks, the super, move training) in each band
	}

	local function newLived(seed: number): Lived
		return {
			credits = 0,
			ranks = { 1, 1 },
			super = 0,
			move = 0,
			spent = 0,
			bonus = 0,
			at = {},
			moveWait = {},
			moveOpen = {},
			worn = {},
			pity = { epic = 0, legendary = 0, mythic = 0 },
			dust = 0,
			drops = 0,
			missions = 1,
			rng = Rng.new(seed),
			hours = 0,
			income = {},
			sinks = {},
		}
	end

	-- spending as a player does on the POWERS screen (first30_sim's order): a new slot's skill, the super when it opens,
	-- move training when the level and the Credits allow, then the lowest skill rank or the super's next, the cheaper
	-- first, while the points and Credits last
	local function livedSpend(cfg: any, s: Lived, level: number)
		local CA = cfg.Abilities
		local M = cfg.Move.ranks
		local band = bandOf(level)
		local function pay(cr: number, pts: number)
			s.credits -= cr
			s.spent += pts
			s.sinks[band] = (s.sinks[band] or 0) + cr
		end
		local function points(): number
			return AbilityRules.pointsEarned(cfg, level, s.bonus) - s.spent
		end
		for r = 1, #M.levels do
			if level >= M.levels[r] and not s.moveOpen[r] then
				s.moveOpen[r] = s.hours
			end
		end
		while true do
			local slots = AbilityRules.skillSlots(cfg, level)
			if #s.ranks < slots then
				if points() < CA.rankPoints[1] or s.credits < CA.rankCredits[1] then
					break
				end
				pay(CA.rankCredits[1], CA.rankPoints[1])
				table.insert(s.ranks, 1)
				continue
			end
			if AbilityRules.superUnlocked(cfg, level) and s.super == 0 then
				if points() < CA.superRankPoints[1] or s.credits < CA.superRankCredits[1] then
					break
				end
				pay(CA.superRankCredits[1], CA.superRankPoints[1])
				s.super = 1
				continue
			end
			local nr = s.move + 1
			if M.levels[nr] and level >= M.levels[nr] and s.credits >= M.costs[nr] then
				pay(M.costs[nr], 0)
				s.move = nr
				s.moveWait[nr] = s.hours - s.moveOpen[nr]
				continue
			end
			local low, li = math.huge, nil
			for i, r in s.ranks do
				if r < low then
					low, li = r, i
				end
			end
			local opts = {}
			if li and low < 5 then
				table.insert(
					opts,
					{ kind = "skill", i = li, pts = CA.rankPoints[low + 1], cr = CA.rankCredits[low + 1] }
				)
			end
			if s.super >= 1 and s.super < 3 then
				local to = s.super + 1
				table.insert(
					opts,
					{ kind = "super", pts = CA.superRankPoints[to], cr = CA.superRankCredits[to] }
				)
			end
			table.sort(opts, function(a, b)
				return a.cr < b.cr
			end)
			local o = opts[1]
			if not o or points() < o.pts or s.credits < o.cr then
				-- (the other one, when the cheaper waits on points)
				local o2 = opts[2]
				if o2 and points() >= o2.pts and s.credits >= o2.cr then
					o = o2
				else
					break
				end
			end
			pay(o.cr, o.pts)
			if o.kind == "skill" then
				s.ranks[o.i] += 1
			else
				s.super += 1
			end
		end
	end

	-- the lived gear: pass 39's loot timeline in short (the play model's drops at the hero's level, worn when
	-- GearMath.better, the rest salvaged into the cheapest next upgrade)
	local function grantPiece(cfg: any, s: Lived, tier: string, boss: boolean, L: number)
		local rng = s.rng
		local zone = GearMath.pieceZone(cfg, tier, boss, L, L)
		local ilvl = GearMath.itemLevel(cfg, rng, GearMath.dropLevel(cfg, zone, L))
		local opts: any = {
			gadget = rng:next() < cfg.Loot.gadgetChance and GearMath.gadgetOk(cfg, tier),
			path = "Volt",
		}
		if tier == "Mythic" then
			local list = {}
			for _, p in s.worn do
				table.insert(list, p)
			end
			opts = { slot = GearMath.mythicSlot(cfg, rng, list) }
		end
		local piece = GearMath.roll(cfg, rng, tier, ilvl, opts)
		s.drops += 1
		piece.id = s.drops
		local worn = s.worn[piece.slot]
		if GearMath.better(cfg, piece, worn, L) then
			s.worn[piece.slot] = piece
			if worn then
				s.dust += GearMath.salvageValue(cfg, worn)
			end
		else
			s.dust += GearMath.salvageValue(cfg, piece)
		end
	end
	local function grant(cfg: any, s: Lived, source: string, L: number)
		local boss = cfg.Loot.sources[source].boss == true
		for _, tier in LootTable.roll(cfg, s.rng, source, { level = L, pity = s.pity }) do
			grantPiece(cfg, s, tier, boss, L)
		end
	end
	local function times(rng: any, rate: number): number
		local n = math.floor(rate)
		if rng:next() < rate - n then
			n += 1
		end
		return n
	end
	local function lootBlock(cfg: any, s: Lived, L: number, skill: number, missions: number)
		local S = cfg.Economy.sim
		local rng = s.rng
		for _ = 1, times(rng, S.per30.incident * skill) do
			grant(cfg, s, "incident", L)
		end
		for _ = 1, times(rng, S.per30.contract * skill) do
			grant(cfg, s, "contract", L)
		end
		for _ = 1, times(rng, EVENTS * skill) do
			grant(cfg, s, "event", L)
		end
		for _ = 1, times(rng, S.per30.boss * skill) do
			local r = rng:next()
			local tier = if r < S.bossTiers[1]
				then "participant"
				elseif r < S.bossTiers[1] + S.bossTiers[2] then "contributor"
				else "mvp"
			for _, source in BossMath.reward(cfg, tier, true).drops do
				grant(cfg, s, source, L)
			end
			if LootTable.mythic(cfg, rng, tier, { level = L, pity = s.pity }) then
				grantPiece(cfg, s, "Mythic", true, L)
			end
			if tier ~= "mvp" and LootTable.legendary(cfg, rng, tier, { level = L, pity = s.pity }) then
				grantPiece(cfg, s, "Legendary", true, L)
			end
		end
		while s.missions < missions do
			s.missions += 1
			local m = cfg.Story.missions[s.missions]
			if m.loot then
				grant(cfg, s, m.loot, math.max(L, m.minLevel))
			end
			s.bonus += m.skillPoints or 0
			-- the mission's story choice (Config.Story.choices: Act 1's three pay 2 Skill Points each)
			for _, ch in cfg.Story.choices or {} do
				if ch.mission == s.missions then
					s.bonus += ch.skillPoints or 0
				end
			end
		end
		while true do
			local best, cost = nil, math.huge
			for _, p in s.worn do
				local c = p.gadget == 0 and GearMath.upgradeCost(cfg, p)
				if c and c < cost then
					best, cost = p, c
				end
			end
			if not best or s.dust < cost then
				break
			end
			s.dust -= cost
			best.up += 1
		end
	end

	local function snapshot(cfg: any, s: Lived, level: number): any
		local list = {}
		for _, p in s.worn do
			table.insert(list, p)
		end
		local tot = GearMath.totals(cfg, list)
		local sum = 0
		for _, r in s.ranks do
			sum += r
		end
		local tiers = {}
		for _, p in list do
			local t = GearMath.tierName(cfg, p)
			tiers[t] = (tiers[t] or 0) + 1
		end
		return {
			hours = s.hours,
			rank = sum / #s.ranks,
			ranks = table.clone(s.ranks),
			super = s.super,
			move = s.move,
			credits = s.credits,
			points = AbilityRules.pointsEarned(cfg, level, s.bonus) - s.spent,
			stats = table.clone(tot.stats),
			score = tot.gearScore,
			tiers = tiers,
			pieces = #list,
		}
	end

	-- one player's run: hoursTo, the Renown by activity in each band, the lived heroes
	local paceCache: { [string]: any } = {}
	local function pace(p: any, base: any?, key: string?): any
		local k = key or p.id
		if paceCache[k] then
			return paceCache[k]
		end
		local cfg = playerConfig(p, base)
		local bySource: { [number]: { [string]: number } } = {}
		local lived: { [number]: Lived } = {}
		local r = EconomySim.run(cfg, HEROES, HOURS, 43, {
			full = true,
			watch = function(
				hi: number,
				h: any,
				b: number,
				credits: number,
				_renown: number,
				by: any,
				at: number
			)
				local band = bandOf(at)
				local row = bySource[band] or {}
				bySource[band] = row
				for kind, v in by do
					row[kind] = (row[kind] or 0) + v
				end
				local s = lived[hi]
				if not s then
					s = newLived(4300 + hi)
					lived[hi] = s
					s.at[3] = snapshot(cfg, s, 3)
				end
				s.hours = b / 2
				lootBlock(cfg, s, at, h.skill, h.missions)
				s.credits += credits
				s.income[band] = (s.income[band] or 0) + credits
				livedSpend(cfg, s, h.level)
				for lv = at + 1, h.level do
					if not s.at[lv] then
						s.at[lv] = snapshot(cfg, s, h.level)
					end
				end
			end,
		})
		local out = { run = r, bySource = bySource, lived = lived, cfg = cfg }
		paceCache[k] = out
		return out
	end

	-- the median lived hero at a level
	local function livedAt(pc: any, level: number): any
		local ranks, supers, moves, credits, points, hours = {}, {}, {}, {}, {}, {}
		local stats: { [string]: { number } } = {}
		local scores = {}
		local tiers: { [string]: number } = {}
		local n = 0
		for _, s in pc.lived do
			local a = s.at[level]
			if a then
				n += 1
				table.insert(ranks, a.rank)
				table.insert(supers, a.super)
				table.insert(moves, a.move)
				table.insert(credits, a.credits)
				table.insert(points, a.points)
				table.insert(hours, a.hours)
				table.insert(scores, a.score)
				for k, v in a.stats do
					stats[k] = stats[k] or {}
					table.insert(stats[k], v)
				end
				for t, c in a.tiers do
					tiers[t] = (tiers[t] or 0) + c
				end
			end
		end
		local st = {}
		for k, l in stats do
			st[k] = median(l)
		end
		for t, c in tiers do
			tiers[t] = c / math.max(1, n)
		end
		return {
			n = n,
			rank = median(ranks),
			super = median(supers),
			move = median(moves),
			credits = median(credits),
			points = median(points),
			hours = median(hours),
			score = median(scores),
			stats = st,
			tiers = tiers,
		}
	end

	---------------------------------------------------------------------------
	-- CurveSim (c): power against the robots
	---------------------------------------------------------------------------
	local E = Config.Enemies
	local SC = E.scale
	local STREET = { "BurglarBot", "BruteBot", "SparkDrone", "SneakBot" }
	local dpsCache: { [string]: number } = {}
	-- pass 27's (and 42's) walk: a robot's damage a second on a hero at 30 studs at level 20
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
			local h = { id = 1, x = 0, y = 3, z = -30, alive = true, lx = 0, lz = 1 }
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
	local function downIn(hp: number, level: number): number
		local out = {}
		for _, kind in STREET do
			local d = dps20(kind) * (SC.dmgBase + SC.dmgPerLevel * level) / (SC.dmgBase + SC.dmgPerLevel * 20)
			table.insert(out, hp / d)
		end
		return median(out)
	end
	local function beatIn(dps: number, level: number, cfg: any?): number
		local out = {}
		for _, kind in STREET do
			table.insert(out, Formulas.enemyHealth(cfg or Config, kind, level) / dps)
		end
		return median(out)
	end
	-- a hero like Sim.hero with the lived gear and ranks
	local function livedHero(set: string, level: number, l: any): any
		local classId = AbilityRules.archetypeOf(Config, set) :: string
		local gear = { Might = 0, Vitality = 0, Focus = 0, Precision = 0, Resolve = 0 }
		for k, v in l.stats do
			gear[k] = v
		end
		local crit = Formulas.critChance(Config, gear.Precision)
		return {
			set = set,
			classId = classId,
			class = Config.Classes[classId],
			level = level,
			gear = gear,
			power = Formulas.power(Config, level, gear.Might),
			crit = crit,
			critMult = 1 + crit * Config.Stats.precision.critBonus,
			maxHealth = Formulas.health(Config, level, gear.Vitality, classId),
			focus = gear.Focus,
			skillRank = math.max(1, math.floor(l.rank)),
			superRank = math.max(1, l.super),
		}
	end
	local livedCache: { [number]: { number } } = {}
	local function livedPower(level: number, l: any): (number, number)
		if livedCache[level] then
			return livedCache[level][1], livedCache[level][2]
		end
		local dps, hp = {}, {}
		for _, set in A.sets do
			local hero = livedHero(set, level, l)
			table.insert(dps, (Sim.bestDamage(Config, hero, false)))
			table.insert(hp, hero.maxHealth)
		end
		livedCache[level] = { median(dps), median(hp) }
		return livedCache[level][1], livedCache[level][2]
	end

	local POWER_LEVELS = { 3, 5, 8, 10, 12, 15, 18, 20, 25, 30, 35, 38, 40, 42, 45, 50 }

	local function fmtH(h: number): string
		if h == math.huge then
			return "-"
		end
		return string.format("%.1f", h)
	end

	test(
		"Polish pass 43 #0a: minutes of play a level band, three players, and what carries each band",
		function()
			local lines = {}
			local shares = {}
			for _, p in PLAYERS do
				local pc = pace(p)
				local hT = pc.run.hoursTo
				local cells = {}
				for _, b in BANDS do
					local from = if b[1] <= 3 then 0 else hT[b[1]]
					table.insert(cells, string.format("%.0f", (hT[b[2]] - from) * 60))
				end
				table.insert(
					lines,
					string.format(
						"| %s (%.1f h a day) | %s | %s h, day %.0f |",
						p.id,
						p.day,
						table.concat(cells, " | "),
						fmtH(hT[CAP]),
						math.ceil(hT[CAP] / p.day)
					)
				)
				check(hT[CAP] < HOURS, p.id .. " reaches the cap inside the run")
				-- which activity carries each band
				shares[p.id] = {}
				for i = 1, #BANDS do
					local row = pc.bySource[i] or {}
					local total = 0
					for _, v in row do
						total += v
					end
					local parts = {}
					for kind, v in row do
						if v / total >= 0.05 then
							table.insert(parts, { kind, v / total })
						end
					end
					table.sort(parts, function(a, b)
						return a[2] > b[2]
					end)
					local txt = {}
					for _, x in parts do
						table.insert(txt, string.format("%s %.0f%%", x[1], x[2] * 100))
					end
					shares[p.id][i] = table.concat(txt, ", ")
				end
			end
			-- the typical player's pace is EconomySim's own: the M9 band
			local typ = pace(PLAYERS[2]).run.hoursTo
			check(typ[CAP] > typ[40], "the cap after 40")
			if report then
				print("\nMinutes of play a band (EconomySim full model; 30 minute blocks):")
				print("| Player | 1-5 | 5-10 | 10-15 | 15-20 | 20-30 | 30-40 | 40-50 | to the cap |")
				for _, l in lines do
					print(l)
				end
				print("\nRenown by activity a band (typical; casual; grinder):")
				for i, b in BANDS do
					print(
						string.format(
							"| %d-%d | %s | %s | %s |",
							b[1],
							b[2],
							shares.typical[i],
							shares.casual[i],
							shares.grinder[i]
						)
					)
				end
			end
		end
	)

	test("Polish pass 43 #0b: the hero as lived against the balance sim's typical hero", function()
		local pc = pace(PLAYERS[2])
		local lines = {}
		for _, L in POWER_LEVELS do
			local l = livedAt(pc, L)
			local tDps, tHp = Sim.typical(Config, L)
			local lDps, lHp = livedPower(L, l)
			-- the lived hero stays within reach of the build the robot curve follows (0.78-1.14 measured)
			check(
				lDps / tDps >= 0.7 and lDps / tDps <= 1.25,
				string.format("level %d: the lived hero's damage %.2f of the typical", L, lDps / tDps)
			)
			local tiers = {}
			for _, t in Config.Gear.tierOrder do
				if l.tiers[t] and l.tiers[t] >= 0.3 then
					table.insert(tiers, string.format("%s %.1f", t, l.tiers[t]))
				end
			end
			table.insert(
				lines,
				string.format(
					"| %d | %s h | %.1f / %d / %d | %s, score %.0f | %.0f Cr, %d pts | %.0f / %.0f (%.2f) | %.0f / %.0f |",
					L,
					fmtH(l.hours),
					l.rank,
					l.super,
					l.move,
					table.concat(tiers, ", "),
					l.score,
					l.credits,
					l.points,
					lDps,
					tDps,
					lDps / tDps,
					lHp,
					tHp
				)
			)
		end
		-- the super: open at Abilities.superLevel, learned (2 points, 300 Credits) when the points are there
		local superAt, points = {}, {}
		for _, s in pc.lived do
			for L = A.superLevel, CAP do
				if s.at[L] and s.at[L].super >= 1 then
					table.insert(superAt, L)
					break
				end
			end
		end
		for _, L in { A.borrowLevel, A.superLevel, A.crossLevel } do
			points[L] = livedAt(pc, L).points
		end
		local superLevel = median(superAt)
		check(
			superLevel >= A.superLevel and superLevel <= A.superLevel + 3,
			"the super is learned within 3 levels"
		)
		-- the real pace's kit at each level up (first30_sim's own spending and drops) over the typical hero
		local f30 = F30.run(Config, { side = "hero", stopLevel = 20, stopStory = true, maxMinutes = 300 })
		local shares = {}
		for _, x in f30.shares do
			if x.level == 5 or x.level == 10 or x.level == 15 or x.level == 20 then
				table.insert(shares, string.format("L%d %.2f", x.level, x.share))
			end
		end
		if report then
			print(
				string.format(
					"\nThe super: open at %d, learned at level %.0f (median; %d points on hand at %d); points on hand at borrowing (%d): %d, at any class (%d): %d",
					A.superLevel,
					superLevel,
					points[A.superLevel],
					A.superLevel,
					A.borrowLevel,
					points[A.borrowLevel],
					A.crossLevel,
					points[A.crossLevel]
				)
			)
			print(
				"The real pace's kit over the typical hero (first30_sim, story-first): "
					.. table.concat(shares, ", ")
			)
			print("\nThe hero as lived (typical player, median) against Sim.typical:")
			print(
				"| Level | Hours | Skill rank / super / move | Worn tiers, gear score | On hand | Damage a second lived / typical (share) | Health lived / typical |"
			)
			for _, l in lines do
				print(l)
			end
		end
	end)

	test("Polish pass 43 #0c: power against the robots and bosses met there, spikes", function()
		local pc = pace(PLAYERS[2])
		local lines = {}
		local prev = nil
		for _, L in POWER_LEVELS do
			local l = livedAt(pc, L)
			local tDps, tHp = Sim.typical(Config, L)
			local lDps, lHp = livedPower(L, l)
			local boss = BossMath.maxHp(Config, 6, L, 0)
			local row = {
				L = L,
				beatT = beatIn(tDps, L),
				beatL = beatIn(lDps, L),
				downT = downIn(tHp, L),
				downL = downIn(lHp, L),
				bossT = boss / (6 * tDps),
				bossL = boss / (6 * lDps),
				lDps = lDps,
			}
			local jump = if prev then (lDps / prev.lDps) ^ (1 / (L - prev.L)) else 1
			-- no wall and no melt: one street robot falls in about a second or less and takes 40+ s to down the hero;
			-- no level jumps the lived damage more than 25% (the catch-up at 3 to 5 and 10 to 12 is the most)
			check(
				row.beatL <= 1.0 and row.downL >= 40 and row.downL <= 65,
				string.format("level %d: the street fight", L)
			)
			check(jump <= 1.25, string.format("level %d: no spike (x%.2f a level)", L, jump))
			table.insert(
				lines,
				string.format(
					"| %d | %.2f / %.2f s | %.0f / %.0f s | %.0f / %.0f s | x%.3f a level |",
					L,
					row.beatL,
					row.beatT,
					row.downL,
					row.downT,
					row.bossL,
					row.bossT,
					jump
				)
			)
			prev = row
		end
		-- a hero meeting an area floor over its level (no gap rule under a floor, pass 42): beat one, downed by one
		local FLOORS = {
			{ 10, "farmland", Config.World.zoneFloor.farmland },
			{ 12, "coast", Config.World.zoneFloor.coast },
			{ 20, "trench", Config.Deep.zoneFloor.trench },
			{ 30, "trenchDeep", Config.Deep.zoneFloor.trenchDeep },
		}
		local floorLines = {}
		for _, f in FLOORS do
			local L, name, floor = f[1], f[2], f[3]
			local l = livedAt(pc, L)
			local lDps, lHp = livedPower(L, l)
			local b, d = beatIn(lDps, floor), downIn(lHp, floor)
			table.insert(
				floorLines,
				string.format(
					"a level %d in the %s (floor %d): beats one in %.2f s (own level %.2f), downed in %.0f s (%.0f)",
					L,
					name,
					floor,
					b,
					beatIn(lDps, L),
					d,
					downIn(lHp, L)
				)
			)
			check(d >= 20, name .. ": a hero who walks in early is not downed in seconds")
		end
		if report then
			print("\nPower against what a level meets (lived / typical):")
			print(
				"| Level | Beat a street robot | Downed by one | 6-hero world boss | Lived damage growth a level since the row before |"
			)
			for _, l in lines do
				print(l)
			end
			print(table.concat(floorLines, "\n"))
		end
	end)

	---------------------------------------------------------------------------
	-- CurveSim (d): what arrives at each level, by kind, and the longest stretch with none
	---------------------------------------------------------------------------
	local function arrivals(cfg: any): { [string]: { [number]: { string } } }
		local out: { [string]: { [number]: { string } } } = { ability = {}, gear = {}, area = {}, story = {} }
		local function put(kind: string, L: number?, what: string)
			if not L or L < 2 or L > CAP then
				return
			end
			out[kind][L] = out[kind][L] or {}
			table.insert(out[kind][L], what)
		end
		local CA = cfg.Abilities
		for i, L in CA.slotLevels do
			if i > 2 then
				put("ability", L, "skill slot " .. i)
			end
		end
		put("ability", CA.superLevel, "super")
		put("ability", CA.borrowLevel, "borrow")
		put("ability", CA.crossLevel, "any class")
		put("ability", CA.secondLoadoutLevel, "second loadout")
		for r, L in cfg.Move.ranks.levels do
			put("ability", L, "move training " .. r)
		end
		for tier, L in cfg.Gear.tierLevel do
			put("gear", L, tier)
		end
		put("gear", cfg.Heroic.minLevel, "Heroic gear")
		local floors: { [number]: boolean } = {}
		for name, L in cfg.World.zoneFloor do
			if not floors[L] then
				floors[L] = true
				put("area", L, name)
			end
		end
		for name, L in cfg.Deep.zoneFloor do
			put("area", L, name)
		end
		for _, m in cfg.Story.missions do
			if not m.opening then
				put("story", m.minLevel, m.name)
			end
		end
		for _, ch in cfg.SideQuests.chains or {} do
			local u = ch.unlock
			if u and u.level and not ch.dev and not ch.retired then
				put("story", u.level, "side quest " .. tostring(ch.name or ch.id))
			end
		end
		return out
	end
	-- the longest stretch (in levels and in the player's hours) between arrivals of a kind, up to the cap
	local function longest(
		levels: { [number]: any },
		hoursTo: { [number]: number }
	): (number, number, number, number)
		local list = { 1 }
		for L in levels do
			table.insert(list, L)
		end
		table.sort(list)
		table.insert(list, CAP)
		local bestL, bestH, from, to = 0, 0, 1, 1
		for i = 2, #list do
			local a, b = list[i - 1], list[i]
			local h = hoursTo[b] - (if a <= 3 then 0 else hoursTo[a])
			if h > bestH then
				bestL, bestH, from, to = b - a, h, a, b
			end
		end
		return bestL, bestH, from, to
	end

	test(
		"Polish pass 43 #0d: dead zones, the longest stretch with no new ability, gear tier, area or story beat",
		function()
			local arr = arrivals(Config)
			local lines = {}
			local any: { [number]: boolean } = {}
			for _, kind in { "ability", "gear", "area", "story" } do
				for L in arr[kind] do
					any[L] = true
				end
			end
			arr.any = any :: any
			for _, kind in { "ability", "gear", "area", "story", "any" } do
				local cells = {}
				for _, p in PLAYERS do
					local hT = pace(p).run.hoursTo
					local lv, h, a, b = longest(arr[kind], hT)
					table.insert(
						cells,
						string.format(
							"%s: %d-%d (%d levels, %.1f h, %.0f days)",
							p.id,
							a,
							b,
							lv,
							h,
							math.max(1, h / p.day)
						)
					)
				end
				table.insert(lines, string.format("| %s | %s |", kind, table.concat(cells, " | ")))
			end
			-- the story's last beat (missions and side quests) and the levels after it
			local lastStory = 0
			for L in arr.story do
				lastStory = math.max(lastStory, L)
			end
			check(lastStory >= 20 and lastStory < 30, string.format("the story's last beat at %d", lastStory))
			if report then
				print("\nThe longest stretch with nothing new of a kind (levels, hours of play, play days):")
				for _, l in lines do
					print(l)
				end
				local rows = {}
				for L = 2, CAP do
					local parts = {}
					for _, kind in { "ability", "gear", "area", "story" } do
						if arr[kind][L] then
							table.insert(parts, kind .. ": " .. table.concat(arr[kind][L], ", "))
						end
					end
					if #parts > 0 then
						table.insert(rows, string.format("L%d %s", L, table.concat(parts, "; ")))
					end
				end
				print(table.concat(rows, "\n"))
			end
		end
	)

	---------------------------------------------------------------------------
	-- CurveSim (e): Credits sinks against income, the cap
	---------------------------------------------------------------------------
	test(
		"Polish pass 43 #0e: Credits sinks against income at each band, move training waits, the cap",
		function()
			local lines = {}
			for _, p in PLAYERS do
				local pc = pace(p)
				local inc, sink = {}, {}
				local waits: { [number]: { number } } = {}
				local onHand50 = {}
				for _, s in pc.lived do
					for i = 1, #BANDS + 1 do
						inc[i] = inc[i] or {}
						sink[i] = sink[i] or {}
						table.insert(inc[i], s.income[i] or 0)
						table.insert(sink[i], s.sinks[i] or 0)
					end
					for r, w in s.moveWait do
						waits[r] = waits[r] or {}
						table.insert(waits[r], w)
					end
					if s.at[CAP] then
						table.insert(onHand50, s.at[CAP].credits)
					end
				end
				local cells = {}
				for i = 1, #BANDS do
					table.insert(
						cells,
						string.format("%.0fk / %.0fk", median(inc[i]) / 1000, median(sink[i]) / 1000)
					)
				end
				local w = {}
				for r = 1, #Config.Move.ranks.levels do
					check(
						waits[r] ~= nil and median(waits[r]) <= 1,
						p.id .. ": move training " .. r .. " is bought within an hour of its level"
					)
					table.insert(
						w,
						string.format("%d: %.1f h", r, if waits[r] then median(waits[r]) else math.huge)
					)
				end
				table.insert(
					lines,
					string.format(
						"| %s | %s | %s | %.0fk |",
						p.id,
						table.concat(cells, " | "),
						table.concat(w, ", "),
						median(onHand50) / 1000
					)
				)
			end
			-- Renown at the cap: thrown away (pass 30's note), Credits keep paying
			local typ = pace(PLAYERS[2])
			local capRow = typ.bySource[#BANDS + 1] or {}
			local capR = 0
			for _, v in capRow do
				capR += v
			end
			check(Progress.addRenown(Config, CAP, 0, 1e6) == CAP, "Renown at the cap adds no level")
			if report then
				print(
					"\nCredits earned / spent on power (ranks, super, move training) a band (k), and the hours from a move rank's level to its purchase:"
				)
				print(
					"| Player | 1-5 | 5-10 | 10-15 | 15-20 | 20-30 | 30-40 | 40-50 | Move training wait | On hand at 50 |"
				)
				for _, l in lines do
					print(l)
				end
				print(
					string.format(
						"Renown earned at the cap by the typical players in the run (thrown away): %.0f",
						capR
					)
				)
			end
		end
	)

	---------------------------------------------------------------------------
	-- CurveSim (f): the first 30 minutes and the real pace to level 20 (first30_sim)
	---------------------------------------------------------------------------
	local function renownBy(r: any): { [number]: { [string]: number } }
		local out = {}
		for _, m in r.moments do
			if m.kind == "pay" then
				local amt = tonumber(string.match(m.text, "%+(%d+) Renown"))
				if amt then
					local what = if string.find(m.text, "^Incident")
						then "incident"
						elseif string.find(m.text, "^Contract") then "contract"
						elseif string.find(m.text, "^World boss") then "boss"
						elseif string.find(m.text, "^Daily") then "daily"
						else "story"
					local band = bandOf(m.level)
					out[band] = out[band] or {}
					out[band][what] = (out[band][what] or 0) + amt * Progress.rookie(Config, m.level)
				end
			end
		end
		return out
	end
	test("Polish pass 43 #0f: the first 30 minutes and the real pace to level 20", function()
		local lines = {}
		for _, run in { { "story-first", 0 }, { "mixed", 2 } } do
			local r = F30.run(
				Config,
				{ side = "hero", between = run[2], stopLevel = 20, stopStory = true, maxMinutes = 300 }
			)
			local join = r.join
			local at30 = 1
			for L, t in r.levelAt do
				if t + join <= 30 * 60 and L > at30 then
					at30 = L
				end
			end
			local function m(t: number?): string
				return if t then F30.fmt(t + join) else "-"
			end
			local bands = {}
			for _, b in BANDS do
				if b[2] <= 20 then
					local a = if b[1] <= 3 then 0 else (r.levelAt[b[1]] or 0)
					local z = r.levelAt[b[2]]
					table.insert(bands, if z then string.format("%.0f", (z - a) / 60) else "-")
				end
			end
			local by = renownBy(r)
			local carry = {}
			for i = 1, 4 do
				local row = by[i] or {}
				local total, top, topV = 0, "-", 0
				for k, v in row do
					total += v
					if v > topV then
						top, topV = k, v
					end
				end
				table.insert(
					carry,
					string.format("%s %.0f%%", top, if total > 0 then topV / total * 100 else 0)
				)
			end
			table.insert(
				lines,
				string.format(
					"| %s | level %d | %s | %s | %s | %s | %s | %s | %s |",
					run[1],
					at30,
					m(r.firsts.rank),
					m(r.firsts.learn),
					m(r.firsts.gear),
					m(r.firsts.boss),
					m(r.firsts.move),
					table.concat(bands, " / "),
					table.concat(carry, " / ")
				)
			)
			check(at30 >= 5, run[1] .. ": level 5 or more by 30 minutes after joining")
		end
		-- after the story: the real pace on past Become One (incidents, contracts, the boss) to level 25
		local after = F30.run(Config, { side = "hero", between = 2, stopLevel = 25, maxMinutes = 900 })
		local la = after.levelAt
		local per15 = if la[20] and la[15] then (la[20] - la[15]) / 5 / 60 else math.huge
		local per20 = if la[25] and la[20] then (la[25] - la[20]) / 5 / 60 else math.huge
		check(per20 > per15, "levels past the story take longer")
		if report then
			print(
				string.format(
					"\nThe real pace (mixed) a level: 15-20 %.1f min, 20-25 %.1f min (x%.1f) once the story is done",
					per15,
					per20,
					per20 / per15
				)
			)
			print(
				"\nThe first 30 minutes (min:s after joining) and the real pace to 20 (minutes a band 1-5 / 5-10 / 10-15 / 15-20; the top activity's Renown share a band):"
			)
			print(
				"| Run | At 30 min | First rank | First new skill | First gear | First boss | First move rank | Bands | Carried by |"
			)
			for _, l in lines do
				print(l)
			end
		end
	end)

	---------------------------------------------------------------------------
	-- #1 flat Renown lumps are paid as is (no rookie boost)
	---------------------------------------------------------------------------
	test(
		"Polish pass 43 #1: flat Renown lumps (episode steps, lore pages, collection sets, the plot) skip the rookie boost",
		function()
			local E = Config.Episodes
			local lines = {}
			for _, row in
				{
					{ "an episode step", E.stepRenown },
					{ "the episode done", E.doneRenown },
					{ "a lore page", Config.Lore.renown.page },
					{ "a collection set", Config.Collect.sets[1].reward.renown },
				}
			do
				local boosted = row[2] * Progress.rookie(Config, 3)
				local before = Progress.addRenown(Config, 3, 0, boosted)
				local after = Progress.addRenown(Config, 3, 0, row[2])
				table.insert(
					lines,
					string.format(
						"%s at level 3: %.0f > %d Renown, level %d > %d",
						row[1],
						boosted,
						row[2],
						before,
						after
					)
				)
				check(before > after, row[1] .. ": the boost was the finding")
			end
			check(
				has("src/server/Services/PassService.luau", "addRenown(player, E.stepRenown, true)"),
				"episode steps exact"
			)
			check(
				has("src/server/Services/PassService.luau", "addRenown(player, E.doneRenown, true)"),
				"the episode's done exact"
			)
			check(
				has("src/server/Services/LoreService.luau", "addRenown(player, r.renown, true)"),
				"lore pages exact"
			)
			check(
				has("src/server/Services/CollectService.luau", "addRenown(player, r.renown, true)"),
				"collection sets exact"
			)
			check(
				has("src/server/Services/PlotService.luau", "addRenown(player, owed.renown, true)"),
				"the plot's roll exact"
			)
			check(
				has("src/server/Services/PlotService.luau", "addRenown(player, got.renown, true)"),
				"the plot's claim exact"
			)
			-- the level-scaled pay keeps the boost (the first session's model): incidents, contracts, missions, dailies
			check(
				has(
					"src/server/Services/IncidentService.luau",
					"addRenown(player, renown, false, inc.plan.level)"
				),
				"incidents keep it"
			)
			check(
				has("src/server/Services/DailyService.luau", "EconomyService.addRenown(player, renown)"),
				"daily quests keep it"
			)
			-- the pacing sim pays the episode the same way
			check(
				has("src/shared/EconomySim.luau", "boosted + ep"),
				"EconomySim pays the episode past the boost"
			)
			if report then
				print("\nFlat lumps at level 3, before > after:")
				print(table.concat(lines, "\n"))
			end
		end
	)

	---------------------------------------------------------------------------
	-- #2 the super's slot gets the POWERS line
	---------------------------------------------------------------------------
	test("Polish pass 43 #2: level 20's POWERS line names the super's slot", function()
		local GuidePlan = require("../src/shared/GuidePlan")
		local S = A.superLevel
		local r = table.find(Config.Move.ranks.levels, S)
		local cost = r and Config.Move.ranks.costs[r] or 0
		local line, later = GuidePlan.powerAt(Config, S, S - 1, cost - 1)
		check(line == "powerSlot", "the super's slot is named while move training waits on its Credits")
		check(r == nil or later == cost, "move training still waits for its Credits")
		line, later = GuidePlan.powerAt(Config, S, S - 1, cost)
		check(line == (if r then "powerBoth" else "powerSlot") and later == nil, "both once it can pay")
		check(GuidePlan.powerAt(Config, S + 1, S - 1, 0) == "powerSlot", "a jump past 20 names it too")
		check(GuidePlan.powerAt(Config, S + 1, S, 0) == nil, "and only once")
		-- the other slots as before (first30_test)
		check(
			GuidePlan.powerAt(Config, 5) == "powerBoth" and GuidePlan.powerAt(Config, 10) == "powerSlot",
			"5 and 10"
		)
		check(GuidePlan.powerAt(Config, 4) == nil, "level 4 opens neither")
	end)
end
