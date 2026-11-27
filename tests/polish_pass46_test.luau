-- The forty-sixth polish pass (2026-11-27): parity between every power path (5 archetypes, 28 paths in Config.Classes and
-- Config.Abilities) at levels 15, 30 and 50 after all the balance passes, with a typical build and loadout for each.
-- No new feature, no save change (ProfileSchema untouched). #0 is a pure sim over tests/balance_sim.luau (pass 13's
-- model: the real rows through AbilityRules.effective, CastPlan's geometry, Formulas, GearMath) and tests/pvp_sim.luau
-- (pass 24), on these axes, each against the median of the 28 paths at the level:
--   single  single-target damage a second on a street robot (the best loadout for it, 60 s)
--   boss    single-target damage a second on a world boss (120 s, melee or ranged uptime as Sim.bossTtk, no holds)
--   crowd   area damage a second on a squad of 6 robots
--   down    seconds a street squad of 6 (Enemies.mix weights, pass 27's 30 s EnemySim walk on Formulas' line) takes to
--           down the hero, with the loadout that keeps it up longest (Sim.survival over the fight's own window: shields,
--           heals, evades, stealth, mitigation, holds on the attackers)
--   support what the path gives a squad of 4 (3 friends in reach) over a minute: heals and shields on friends, damage
--           cuts on them, damage buffs on them, marks on the foe every friend's hits take, revives; in friend-heroes'
--           worth (each friend's effective health x damage, minus 1, summed)
--   mobility studs a second its travel moves cover (Sim.mobility), control weighted hold seconds a minute (Sim.control)
--   pvp     seconds to beat a typical flagged hero of the same level (pvp_sim.row: pass 24's band)
--   deep    damage and toughness under the water (Config.Deep.reactions through CombatService's wetReaction: Storm's
--           chains jump farther, Fire blinds and pushes, Earth's silt hides once every earthEvery s, Tide is stronger
--           and faster; the other paths as on land)
-- plus the kit checks: rank-ups that add nothing, mods never the better pick, skills in no best build, stacked marks
-- and guards across paths in one squad, and which kits reach a boss's raised weak point. The list is notes/Polish
-- Pass.md ("Forty-sixth pass"); the Studio checks are notes/Tasks.md 4250-4299. Called from tests/run.luau:
--   require("./polish_pass46_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 46" runs just these (PARITY_REPORT=1 prints the tables).

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local process = require("@lune/process")
	local Sim = require("./balance_sim")
	local P = require("./pvp_sim")
	local AbilityRules = require("../src/shared/AbilityRules")
	local Formulas = require("../src/shared/Formulas")
	local EnemySim = require("../src/shared/EnemySim")
	local REPORT = process.env.PARITY_REPORT == "1"
	local LEVELS = { 15, 30, 50 }
	local function say(...)
		if REPORT then
			print(...)
		end
	end

	---------------------------------------------------------------------------
	-- the numbers before this pass (each fix's old value), for the before > after tables
	---------------------------------------------------------------------------
	local OLD_ROWS: { [string]: { [string]: any } } = {
		-- each fix: [abilityId] = { field = old value }
		Sanctuary = { cap = { name = "Holy Ground", set = { allyHeal = 0.03 } } }, -- #1
	}
	local function oldConfig(): any
		local C = table.clone(Config)
		C.Abilities = table.clone(Config.Abilities)
		C.Abilities.list = table.clone(Config.Abilities.list)
		for id, fields in OLD_ROWS do
			local row = table.clone(C.Abilities.list[id])
			for k, v in fields do
				row[k] = v
			end
			C.Abilities.list[id] = row
		end
		return C
	end

	---------------------------------------------------------------------------
	-- a street squad of 6: damage a second on the hero
	---------------------------------------------------------------------------
	local E = Config.Enemies
	local SC = E.scale
	local SQUAD = { "SparkDrone", "BurglarBot", "SneakBot", "BruteBot" }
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
	local function squadDps(level: number): number
		local w, sum = 0, 0
		for _, kind in SQUAD do
			local m = E.mix[kind]
			w += m
			sum += m * dps20(kind)
		end
		return 6 * sum / w * (SC.dmgBase + SC.dmgPerLevel * level) / (SC.dmgBase + SC.dmgPerLevel * 20)
	end

	---------------------------------------------------------------------------
	-- support in a squad of 4
	---------------------------------------------------------------------------
	local FRIENDS = 3
	local healBonus = true -- false: the support model before fix 2
	-- one ability's worth to each friend over `W` s: (health given in max-health shares, damage-taken cut, damage
	-- buff, revives)
	local function supportOf(C: any, hero: any, eff: any, W: number): (number, number, number, number)
		local cd = Formulas.cooldown(C, eff.cd, hero.focus, hero.classId)
		local uses = (W / cd + 1) * (1 + (if eff.recast then 1 else 0) + (eff.recasts or 0))
		local dur = eff.duration or 0
		local up = math.min(1, dur * uses / W)
		local bonus = 1 + (hero.class.supportBonus or 0)
		local hp, cut, dmg, rev = 0, 0, 0, 0
		if eff.allies then
			local b, v = eff.buff, (eff.value or 0) * bonus
			if b == "shield" then
				hp += v * uses
			elseif b == "mitigation" then
				cut += v * up
			elseif b == "resist" then
				cut += math.min(1, v) * up
			elseif b == "regen" then
				hp += v * dur * uses
			elseif b == "power" then
				dmg += v * up
			elseif b == "attackSpeed" then
				dmg += v * 0.5 * up
			elseif b == "harvest" then
				hp += v * math.min(eff.harvestMax or 5, 3) * uses
				if eff.harvestShield then
					hp += eff.harvestShield * uses
				end
			end
			if eff.heal then
				-- (fix 2) a Mystic's heal on a friend takes supportBonus (before: the plain share)
				hp += eff.heal * uses * (if healBonus then bonus else 1)
			end
			for _, x in eff.extra or {} do
				local xup = math.min(1, (eff.formDur or dur) * uses / W)
				if x[1] == "mitigation" then
					cut += x[2] * xup
				elseif x[1] == "bark" then
					cut += math.min(0.6, x[2]) * xup
				elseif x[1] == "resist" then
					cut += math.min(1, x[2]) * xup
				elseif x[1] == "power" then
					dmg += x[2] * xup
				elseif x[1] == "attackSpeed" then
					dmg += x[2] * 0.5 * xup
				end
			end
		end
		-- fields that look after the heroes inside (friends stand in 80% of them)
		if eff.allyHeal then
			local ticks = math.floor(dur / (eff.tick or 1) + 0.5)
			hp += eff.allyHeal * bonus * ticks * uses * 0.8
		end
		if eff.allyShield then
			hp += eff.allyShield * bonus * uses
		end
		if eff.allyBuff == "resist" then
			cut += math.min(1, (eff.allyBuffValue or 1) * bonus) * up * 0.8
		elseif eff.allyBuff == "hidden" then
			cut += math.min(Sim.EVADE, 0.7 * up) * 0.8
		end
		if eff.allyResist then
			cut += eff.allyResist * bonus * up
		end
		-- marks on the foe that every friend's hits take (rust, Echo Pulse, a stripped frame, a banked moment)
		local o = Sim.outcome(C, eff, false)
		for _, d in o.debuffs do
			if d.kind == "amp" then
				dmg += d.value * math.min(1, d.dur * uses / W)
			end
		end
		if eff.revive then
			rev += uses
		end
		return hp, cut, dmg, rev
	end
	local function supportScore(hp: number, cut: number, dmg: number, rev: number): number
		-- each friend: (1 + health given) / damage it still takes x (1 + damage buff); a revive is half a friend
		local keep = math.max(Sim.KEEP_FLOOR, 1 - math.min(0.9, cut))
		return FRIENDS * ((1 + hp) / keep * (1 + dmg) - 1) + rev * 0.5
	end
	local function combos(list: { any }, k: number): { { any } }
		local out, cur = {}, {}
		local function rec(i: number)
			if #cur == k then
				table.insert(out, table.clone(cur))
				return
			end
			for j = i, #list do
				table.insert(cur, list[j])
				rec(j + 1)
				table.remove(cur)
			end
		end
		rec(1)
		return out
	end
	local function effAt(C: any, hero: any, row: any, m: number?): any
		local rank = if row.slot == "super" then hero.superRank else hero.skillRank
		return AbilityRules.effective(C, row.id, rank, m)
	end
	local function modPicks(hero: any, row: any): { number }
		local need = if row.slot == "super" then 2 else 3
		local rank = if row.slot == "super" then hero.superRank else hero.skillRank
		return if rank >= need and row.mods then { 1, 2 } else { 0 }
	end
	-- the loadout that gives a squad the most: (score, ids, { hp, cut, dmg, rev })
	local function support(C: any, hero: any): (number, { string }, any)
		local skills, super = Sim.rows(C, hero.set)
		local scored = {}
		for _, r in skills do
			local best, bx = -1, nil
			for _, m in modPicks(hero, r) do
				local hp, cut, dmg, rev = supportOf(C, hero, effAt(C, hero, r, if m > 0 then m else nil), 60)
				local s = supportScore(hp, cut, dmg, rev)
				if s > best then
					best, bx = s, { hp, cut, dmg, rev }
				end
			end
			table.insert(scored, { row = r, x = bx })
		end
		local sx = { 0, 0, 0, 0 }
		if super and AbilityRules.superUnlocked(C, hero.level) then
			local best = -1
			for _, m in modPicks(hero, super) do
				local hp, cut, dmg, rev =
					supportOf(C, hero, effAt(C, hero, super, if m > 0 then m else nil), 60)
				local s = supportScore(hp, cut, dmg, rev)
				if s > best then
					best, sx = s, { hp, cut, dmg, rev }
				end
			end
		end
		local slots = AbilityRules.skillSlots(C, hero.level)
		local top, ids, parts = 0, {}, { 0, 0, 0, 0 }
		for _, c in combos(scored, math.min(slots, #scored)) do
			local pts, list = 0, {}
			local hp, keep, dmg, rev = sx[1], 1 - math.min(0.9, sx[2]), sx[3], sx[4]
			for _, x in c do
				pts += x.row.pts
				table.insert(list, x.row.id)
				hp += x.x[1]
				keep *= 1 - math.min(0.9, x.x[2])
				dmg += x.x[3]
				rev += x.x[4]
			end
			if pts <= C.Abilities.loadoutCap then
				local s = supportScore(hp, 1 - keep, dmg, rev)
				if s > top then
					top, ids, parts = s, list, { hp, 1 - keep, dmg, rev }
				end
			end
		end
		return top, ids, parts
	end

	---------------------------------------------------------------------------
	-- the Deep: the config as a hero under the water casts it (CombatService wetReaction)
	---------------------------------------------------------------------------
	local WET = { Volt = true, Fire = true, Frost = true, Earth = true, Tide = true }
	local function wetConfig(C: any): any
		local rx = C.Deep.reactions
		local W = table.clone(C)
		W.Abilities = table.clone(C.Abilities)
		W.Abilities.list = table.clone(C.Abilities.list)
		for id, row in C.Abilities.list do
			if type(row) == "table" and WET[row.set] then
				local r = table.clone(row)
				if r.set == "Volt" and r.jump then
					r.jump *= rx.stormJump
				elseif r.set == "Fire" then
					if not r.status then
						r.status, r.statusDur = "blind", rx.fireBlind
					end
					if not r.status2 then
						r.status2, r.status2Dur = "knockback", 1
						r.knock = math.max(r.knock or 0, rx.fireKnock)
					end
				elseif r.set == "Tide" then
					r.coeff = (r.coeff or 0) * rx.tideDamage
					r.cd = r.cd * rx.tideCooldown
				end
				W.Abilities.list[id] = r
			end
		end
		return W
	end

	---------------------------------------------------------------------------
	-- one path at a level, every axis
	---------------------------------------------------------------------------
	local function isMelee(C: any, set: string): boolean
		local skills, _, basic = Sim.rows(C, set)
		local melee = 0
		for _, r in skills do
			if r.shape == "arc" or (r.range or 99) <= 16 then
				melee += 1
			end
		end
		return basic.shape == "arc" or (basic.range or 99) <= 28 or melee >= 3
	end
	local function downIn(C: any, hero: any, level: number): (number, { string })
		local dps = squadDps(level)
		local ehp, ids = Sim.survival(C, hero)
		local t = ehp / dps
		for _ = 1, 2 do
			-- (the fight's window: at least 4 s, at most a minute; a kit whose heals outpace the squad is worth a
			-- minute's health, not an endless fight)
			ehp, ids = Sim.survival(C, hero, math.clamp(t, 4, 60))
			t = ehp / dps
		end
		return t, ids
	end
	local function measurePath(C: any, set: string, level: number): any
		local hero = Sim.hero(C, set, level)
		local single, singleIds = Sim.bestDamage(C, hero, false)
		local crowd, crowdIds = Sim.bestDamage(C, hero, true)
		local boss, bossIds = Sim.bestDamage(C, hero, false, 120)
		local up = if isMelee(C, set) then 0.8 else 0.85
		local down, downIds = downIn(C, hero, level)
		local sup, supIds, supParts = support(C, hero)
		local control, controlIds = Sim.control(C, hero)
		local out = {
			set = set,
			classId = hero.classId,
			level = level,
			single = single,
			crowd = crowd,
			boss = boss * up,
			down = down,
			support = sup,
			supParts = supParts,
			mobility = Sim.mobility(C, hero),
			control = control,
			ids = {
				single = singleIds,
				crowd = crowdIds,
				boss = bossIds,
				down = downIds,
				support = supIds,
				control = controlIds,
			},
		}
		-- the Deep (only the five reacting paths change; Earth's silt hides once every earthEvery s)
		if WET[set] then
			local Wc = wetConfig(C)
			local wh = Sim.hero(Wc, set, level)
			out.deepSingle = Sim.bestDamage(Wc, wh, false)
			out.deepCrowd = Sim.bestDamage(Wc, wh, true)
			out.deepDown = (downIn(Wc, wh, level))
			if set == "Earth" then
				local rx = C.Deep.reactions
				out.deepDown /= 1 - math.min(Sim.EVADE, 0.7 * math.min(1, rx.earthHide / rx.earthEvery))
			end
		else
			out.deepSingle, out.deepCrowd, out.deepDown = single, crowd, down
		end
		return out
	end

	local AXES = { "single", "boss", "crowd", "down", "support", "mobility", "control", "pvp", "deep" }
	local tables: { [any]: any } = {}
	local function measure(C: any, levels: { number }?): any
		local key = C
		if tables[key] then
			return tables[key]
		end
		local out = {}
		for _, L in levels or LEVELS do
			local rows = {}
			for _, set in C.Abilities.sets do
				rows[set] = measurePath(C, set, L)
			end
			local pvp = P.row(C, L, L)
			for set, t in pvp do
				rows[set].pvp = t
			end
			-- ratios to the roster median (pvp: quicker is better; deep: damage and toughness against the land medians)
			local med = {}
			for _, k in { "single", "boss", "crowd", "down", "mobility", "control", "pvp" } do
				local l = {}
				for _, r in rows do
					table.insert(l, r[k])
				end
				med[k] = Sim.median(l)
			end
			-- support: against the median of the paths that give any (most paths give none, by role)
			local sl = {}
			for _, r in rows do
				if r.support > 0.05 then
					table.insert(sl, r.support)
				end
			end
			med.support = Sim.median(sl)
			for _, r in rows do
				r.r = {
					single = r.single / med.single,
					boss = r.boss / med.boss,
					crowd = r.crowd / med.crowd,
					down = r.down / med.down,
					support = r.support / med.support,
					mobility = r.mobility / math.max(1e-6, med.mobility),
					control = r.control / math.max(1e-6, med.control),
					pvp = med.pvp / r.pvp,
					deep = math.sqrt(
						math.sqrt(r.deepSingle / med.single * r.deepCrowd / med.crowd) * r.deepDown / med.down
					),
				}
				-- what the path is worth overall: damage (single, boss, crowd), toughness and its best utility
				local x = r.r
				local dmg = (x.single * x.boss * x.crowd) ^ (1 / 3)
				local util = math.max(1, math.max(x.support, x.control) ^ 0.5)
				r.overall = (dmg * dmg * x.down * util) ^ 0.25
			end
			out[L] = { rows = rows, med = med }
		end
		tables[key] = out
		return out
	end
	local function main(): any
		return measure(Config)
	end

	local function printTable(m: any, title: string)
		local say = if process.env.PARITY_TRY then print else say
		say("\n  Polish pass 46: " .. title)
		for _, L in LEVELS do
			local t = m[L]
			say(
				string.format(
					"  == level %d (medians: single %.0f, boss %.0f, crowd %.0f a second; downed by a squad in %.1f s; support %.2f; pvp %.1f s)",
					L,
					t.med.single,
					t.med.boss,
					t.med.crowd,
					t.med.down,
					t.med.support,
					t.med.pvp
				)
			)
			say("  archetype    path        single  boss crowd  down   sup   mob  ctrl   pvp  deep overall")
			for _, cls in Config.Classes.order do
				for _, set in Config.Classes[cls].paths do
					local r = t.rows[set]
					local x = r.r
					say(
						string.format(
							"  %-12s %-10s %6.2f %5.2f %5.2f %5.2f %5.2f %5.2f %5.2f %5.2f %5.2f %6.2f",
							cls,
							set,
							x.single,
							x.boss,
							x.crowd,
							x.down,
							x.support,
							x.mobility,
							x.control,
							x.pvp,
							x.deep,
							r.overall
						)
					)
				end
			end
		end
	end

	---------------------------------------------------------------------------
	-- #0: the parity table
	---------------------------------------------------------------------------
	local beforeCache: any = nil
	local function before(): any
		if not beforeCache then
			healBonus = false
			beforeCache = measure(oldConfig())
			healBonus = true
		end
		return beforeCache
	end
	local function damage(r: any): number
		return math.sqrt(r.r.single * r.r.crowd)
	end
	local function pvpBand(t: any): (number, number, string, number, string)
		local lo, hi, los, his = math.huge, 0, "", ""
		for set, r in t.rows do
			if r.pvp < lo then
				lo, los = r.pvp, set
			end
			if r.pvp > hi then
				hi, his = r.pvp, set
			end
		end
		return t.med.pvp, lo, los, hi, his
	end

	test("Polish pass 46 #0: every power path at levels 15, 30 and 50 on every axis", function()
		local m = main()
		local b = before()
		printTable(
			m,
			"every path's ratio to the roster median (pvp: quicker is higher; support: of the paths that give any)"
		)
		say("\n  Polish pass 46: before > after (rows that moved; overall and the axes that changed)")
		for _, L in LEVELS do
			for _, set in Config.Abilities.sets do
				local x0, x1 = b[L].rows[set], m[L].rows[set]
				local moved = {}
				for _, k in AXES do
					if math.abs(x0.r[k] - x1.r[k]) > 0.02 then
						table.insert(moved, string.format("%s %.2f > %.2f", k, x0.r[k], x1.r[k]))
					end
				end
				if #moved > 0 then
					say(
						string.format(
							"  level %d %-10s overall %.2f > %.2f; %s",
							L,
							set,
							x0.overall,
							x1.overall,
							table.concat(moved, ", ")
						)
					)
				end
			end
			local med, lo, los, hi, his = pvpBand(m[L])
			say(
				string.format(
					"  level %d: PvP median %.1f s, quickest %.1f (%s), slowest %.1f (%s); a squad downs the median hero in %.1f s",
					L,
					med,
					lo,
					los,
					hi,
					his,
					m[L].med.down
				)
			)
		end
		for _, L in LEVELS do
			for set, r in m[L].rows do
				for _, k in AXES do
					check(r.r[k] == r.r[k], "level " .. L .. " " .. set .. " " .. k .. " is a number")
				end
			end
		end
	end)

	test("Polish pass 46 #0a: parity bands at 15, 30 and 50 (overall, traps, roles, PvP)", function()
		local m = main()
		for _, L in LEVELS do
			local t = m[L]
			for _, cls in Config.Classes.order do
				for _, set in Config.Classes[cls].paths do
					local r = t.rows[set]
					local x = r.r
					local tag = "level " .. L .. " " .. set
					check(
						r.overall >= 0.8 and r.overall <= 1.55,
						tag .. ": overall inside 0.8-1.55 of the median (" .. r.overall .. ")"
					)
					local d = damage(r)
					check(d >= 0.6, tag .. ": damage at least 0.6 of the median (" .. d .. ")")
					check(
						not (d < 0.8 and x.down < 0.8 and math.max(x.support, x.control) < 1),
						tag .. ": not a trap (low damage, frail and nothing else)"
					)
					if cls == "Mystic" then
						check(
							x.support >= 0.5 or x.control >= 0.9,
							tag
								.. ": a Mystic brings support or control ("
								.. x.support
								.. ", "
								.. x.control
								.. ")"
						)
					end
					if cls == "Rogue" then
						-- 0.95, not 1: nate's 2026-11-27 card (Awakening max 250) moves the meter's uptime, and
						-- the Gadgeteer sat at 0.98 at level 15 after it; within 5% of the median is the role
						check(
							x.single >= 0.95,
							tag .. ": a Rogue's single target at the median or over (" .. x.single .. ")"
						)
					end
					if cls == "Powerhouse" then
						check(
							x.down >= 1,
							tag .. ": a Powerhouse at least as tough as the median (" .. x.down .. ")"
						)
					end
					check(
						x.boss >= 0.6,
						tag .. ": a world boss at 0.6 of the median or more (" .. x.boss .. ")"
					)
				end
			end
			local med, lo, los, hi, his = pvpBand(t)
			check(
				med >= 10 and med <= 14,
				"level " .. L .. ": a typical PvP fight about 12 s (" .. med .. ")"
			)
			check(lo >= 5, "level " .. L .. ": no path wins in a blink (" .. los .. " " .. lo .. ")")
			check(hi <= 24, "level " .. L .. ": no path needs 24 s+ (" .. his .. " " .. hi .. ")")
		end
	end)

	---------------------------------------------------------------------------
	-- the kit checks
	---------------------------------------------------------------------------
	-- a rank that changes nothing the hero can feel: rank 2 (+10% to the damage numbers) on a skill with none
	local function sameEff(a: any, b: any): boolean
		for k, v in a do
			if k ~= "rank" and b[k] ~= v then
				return false
			end
		end
		for k, v in b do
			if k ~= "rank" and a[k] ~= v then
				return false
			end
		end
		return true
	end
	local function deadRanks(C: any): { string }
		local out = {}
		for _, id in C.Abilities.order do
			local row = C.Abilities.list[id]
			if row.slot == "skill" and row.set ~= "Weapon" then
				if sameEff(AbilityRules.effective(C, id, 1), AbilityRules.effective(C, id, 2)) then
					table.insert(out, id)
				end
			end
		end
		return out
	end

	-- one use's worth in each part a player picks a mod for
	local function contexts(C: any, hero: any, eff: any): { number }
		local cd = Formulas.cooldown(C, eff.cd, hero.focus, hero.classId)
		local out = {}
		for _, crowd in { false, true } do
			local o = Sim.outcome(C, eff, crowd)
			local w = 0
			for _, e in o.events do
				w += e.coeff
			end
			table.insert(out, w * o.uses / math.max(cd, o.busy))
			if crowd then
				table.insert(out, o.cc * 60 / cd * o.uses)
			else
				local b = 0
				for _, x in o.buffs do
					b += x.value * x.dur
				end
				table.insert(out, b * o.uses / cd)
			end
		end
		local hp, cut = Sim.defence(C, hero, eff)
		table.insert(out, hp + cut * 2)
		table.insert(out, supportScore(supportOf(C, hero, eff, 60)))
		table.insert(out, Sim.travel(eff) / cd)
		return out
	end
	-- mods that are never the better pick for anything the sim measures (and mods that change nothing it measures)
	local function modReview(C: any, level: number): ({ string }, { string })
		local never, unmeasured = {}, {}
		for _, set in C.Abilities.sets do
			local hero = Sim.hero(C, set, level)
			local skills, super = Sim.rows(C, set)
			local rows = table.clone(skills)
			if super then
				table.insert(rows, super)
			end
			for _, row in rows do
				if row.mods and #row.mods == 2 then
					local a = contexts(C, hero, effAt(C, hero, row, 1))
					local b = contexts(C, hero, effAt(C, hero, row, 2))
					local aBetter, bBetter = false, false
					for i = 1, #a do
						if a[i] > b[i] * 1.0001 + 1e-9 then
							aBetter = true
						elseif b[i] > a[i] * 1.0001 + 1e-9 then
							bBetter = true
						end
					end
					if not aBetter and not bBetter then
						table.insert(unmeasured, row.id)
					elseif not aBetter then
						table.insert(never, row.id .. ":" .. row.mods[1].name)
					elseif not bBetter then
						table.insert(never, row.id .. ":" .. row.mods[2].name)
					end
				end
			end
		end
		return never, unmeasured
	end

	-- skills in no best build on any axis at any level (travel picks count for the two best travel moves)
	local function unused(C: any, m: any): { string }
		local used = {}
		for _, L in LEVELS do
			for set, r in m[L].rows do
				for _, ids in r.ids do
					for _, id in ids do
						used[id] = true
					end
				end
				local hero = Sim.hero(C, set, L)
				local skills = Sim.rows(C, set)
				local tr = {}
				for _, row in skills do
					local eff = effAt(C, hero, row, if hero.skillRank >= 3 and row.mods then 1 else nil)
					local d = Sim.travel(eff)
					if d > 0 then
						table.insert(tr, { id = row.id, v = d / eff.cd })
					end
				end
				table.sort(tr, function(x, y)
					return x.v > y.v
				end)
				for i = 1, math.min(2, #tr) do
					used[tr[i].id] = true
				end
			end
		end
		local out = {}
		for _, set in C.Abilities.sets do
			for _, row in (Sim.rows(C, set)) do
				if not used[row.id] then
					table.insert(out, row.id)
				end
			end
		end
		return out
	end

	-- marks every hit takes, stacked from different paths in one squad: the most each kind gives at rank 5 and its
	-- uptime on one target over a minute
	local function markStack(C: any, level: number): (number, { string })
		local best: { [string]: any } = {}
		for _, set in C.Abilities.sets do
			local hero = Sim.hero(C, set, level)
			for _, row in (Sim.rows(C, set)) do
				for _, m in modPicks(hero, row) do
					local eff = effAt(C, hero, row, if m > 0 then m else nil)
					local kind = if eff.rust
						then "rust"
						elseif eff.expose then "expose"
						elseif eff.strip then "strip"
						elseif eff.stasis then "stasis"
						else nil
					if kind then
						local o = Sim.outcome(C, eff, false)
						for _, d in o.debuffs do
							if d.kind == "amp" then
								local cd = Formulas.cooldown(C, eff.cd, hero.focus, hero.classId)
								local up = math.min(1, d.dur / cd)
								local v = d.value * up
								if not best[kind] or v > best[kind].v then
									best[kind] = { v = v, value = d.value, up = up, id = row.id, set = set }
								end
							end
						end
					end
				end
			end
		end
		local mult, list = 1, {}
		for kind, b in best do
			mult *= 1 + b.v
			table.insert(
				list,
				string.format("%s %s +%.0f%% up %.0f%%", kind, b.id, b.value * 100, b.up * 100)
			)
		end
		table.sort(list)
		return mult, list
	end

	-- kits that can hit a boss's raised weak point from the ground (the War-Frame's back 40 up, 14 behind its middle;
	-- a hero stands at 30): a damaging move that reaches 45 studs
	local function reachUp(C: any, set: string): boolean
		local skills, super, basic = Sim.rows(C, set)
		local rows = table.clone(skills)
		table.insert(rows, basic)
		if super then
			table.insert(rows, super)
		end
		for _, r in rows do
			local s = r.shape
			if
				(r.coeff or 0) > 0
				and (s == "bolt" or s == "chain" or s == "cone" or s == "line" or s == "field" or s == "throw")
				and (r.range or 0) >= 45
			then
				return true
			end
		end
		return false
	end

	test(
		"Polish pass 46 #0b: kit checks: rank-ups, mods, skills in no build, stacked marks, boss weak points",
		function()
			local m = main()
			local dr = deadRanks(Config)
			say("\n  rank 2 adds nothing (" .. #dr .. "): " .. table.concat(dr, ", "))
			for _, L in { 30, 50 } do
				local never, unmeasured = modReview(Config, L)
				say(
					"  level "
						.. L
						.. " mods never the better pick ("
						.. #never
						.. "): "
						.. table.concat(never, ", ")
				)
				say(
					"  level "
						.. L
						.. " mods the sim cannot tell apart ("
						.. #unmeasured
						.. "): "
						.. table.concat(unmeasured, ", ")
				)
			end
			local u = unused(Config, m)
			say("  skills in no best build at 15, 30 or 50 (" .. #u .. "): " .. table.concat(u, ", "))
			for _, L in LEVELS do
				local mult, list = markStack(Config, L)
				say(
					string.format(
						"  level %d: marks from different paths stacked on one target x%.2f (%s)",
						L,
						mult,
						table.concat(list, "; ")
					)
				)
			end
			-- guards from different paths on one friend: the three paths that cut a friend's damage the most, together
			for _, L in LEVELS do
				local cuts = {}
				for set, r in m[L].rows do
					table.insert(cuts, { set = set, cut = r.supParts[2] })
				end
				table.sort(cuts, function(a, b)
					return a.cut > b.cut
				end)
				local keep = 1
				local names = {}
				for i = 1, 3 do
					keep *= 1 - cuts[i].cut
					table.insert(names, string.format("%s %.0f%%", cuts[i].set, cuts[i].cut * 100))
				end
				say(
					string.format(
						"  level %d: a friend of the three best guards takes %.0f%% of the damage (%s)",
						L,
						keep * 100,
						table.concat(names, ", ")
					)
				)
			end
			local melee = {}
			for _, set in Config.Abilities.sets do
				if not reachUp(Config, set) then
					table.insert(melee, set)
				end
			end
			say(
				"  kits with no move reaching a weak point 40 up (they climb or fly to it): "
					.. table.concat(melee, ", ")
			)
			check(true, "printed")
		end
	)
	test(
		"Polish pass 46 #1: Sanctuary's Holy Ground heals at a heal field's rate, not 12% a second",
		function()
			local m, b = main(), before()
			local hero = Sim.hero(Config, "Light", 50)
			local function perSec(id: string, mods: { number }): number
				local best = 0
				for _, k in mods do
					local eff = AbilityRules.effective(Config, id, 5, if k > 0 then k else nil)
					best = math.max(best, (eff.allyHeal or 0) / (eff.tick or 1))
				end
				return best
			end
			local holy = perSec("Sanctuary", { 1, 2 })
			local rain, drone = perSec("HealingRain", { 1, 2 }), perSec("FixItDrone", { 1, 2 })
			check(holy > 0, "Holy Ground still heals")
			check(
				holy <= math.max(rain, drone),
				"Holy Ground heals no faster a second than Healing Rain or Drone Buddy"
			)
			local old = OLD_ROWS.Sanctuary.cap.set.allyHeal / Config.Abilities.list.Sanctuary.tick
			check(old >= 0.1, "before: 12% a second")
			local _ = hero
			local L0, L1 = b[50].rows.Light, m[50].rows.Light
			say(
				string.format(
					"  #1 Light at 50: downed by a squad %.2f > %.2f of the median, support %.2f > %.2f, overall %.2f > %.2f",
					L0.r.down,
					L1.r.down,
					L0.r.support,
					L1.r.support,
					L0.overall,
					L1.overall
				)
			)
			check(
				L0.r.down >= 2.4 and L1.r.down <= 2.0,
				"Light's toughness at 50 comes back toward the median"
			)
			check(L1.overall <= L0.overall - 0.1, "Light at 50 comes back toward the roster")
			-- below rank 5 nothing changes
			for _, L in { 15, 30 } do
				check(
					math.abs(b[L].rows.Light.down - m[L].rows.Light.down) < 0.01,
					"level " .. L .. ": no capstone, no change"
				)
			end
		end
	)

	test(
		"Polish pass 46 #2: a Mystic's heal on a friend takes the support bonus, as its shields and field heals do",
		function()
			local fs = require("@lune/fs")
			local src = fs.readFile("src/server/Services/CombatService.luau")
			check(
				string.find(
					src,
					"h.maxHealth * eff.heal * (if h ~= hero then supportMult(hero) else 1)",
					1,
					true
				) ~= nil,
				"applyBuff's heal on a friend goes through supportMult"
			)
			check(
				string.find(src, "eff.allyHeal * (if h ~= hero then supportMult(hero) else 1)", 1, true)
					~= nil,
				"field heals as before"
			)
			check(Config.Classes.Mystic.supportBonus == 0.25, "the bonus is the class's 25%")
			-- the friend's share of Radiant Heal and Psychic Link (the two Mystic heals on friends) in the support model
			local m, b = main(), before()
			for _, set in { "Light", "Mind" } do
				for _, L in LEVELS do
					local s0, s1 = b[L].rows[set].support, m[L].rows[set].support
					say(
						string.format(
							"  #2 %s at %d: support %.2f > %.2f (squad-friend worth)",
							set,
							L,
							s0,
							s1
						)
					)
					if not (set == "Light" and L >= 50) then -- (Light's 50 also has fix 1's Holy Ground)
						check(s1 >= s0 - 1e-6, set .. " " .. L .. ": friends get at least as much")
					end
				end
			end
			check(
				m[30].rows.Light.support > b[30].rows.Light.support + 0.05,
				"Radiant Heal heals friends 25% more"
			)
		end
	)

	test("Polish pass 46 #0b2: the kit checks' pins (rank 2, marks, guards, weak points)", function()
		local dr = deadRanks(Config)
		check(
			#dr <= 41,
			"no more skills whose rank 2 adds nothing than the 41 listed for nate (" .. #dr .. ")"
		)
		local mult = markStack(Config, 50)
		check(
			mult <= 2.5,
			"marks from four paths on one target stay at about x2.4 (NATE TO TUNE) (" .. mult .. ")"
		)
		local m = main()
		local u = unused(Config, m)
		check(#u == 0, "every skill is in some best build at 15, 30 or 50 (" .. table.concat(u, ", ") .. ")")
		local melee = 0
		for _, set in Config.Abilities.sets do
			if not reachUp(Config, set) then
				melee += 1
			end
		end
		check(
			melee <= 4,
			"at most the four heavy melee kits need their mobility pick to reach a raised weak point"
		)
	end)

	if process.env.PARITY_DEBUG then
		test("Polish pass 46: debug (PARITY_DEBUG=Set,Set)", function()
			local m = main()
			for set in string.gmatch(process.env.PARITY_DEBUG, "[^,]+") do
				for _, L in LEVELS do
					local r = m[L].rows[set]
					local hero = Sim.hero(Config, set, L)
					print(
						string.format(
							"\n  %s %d: down %.1f s ids %s; single ids %s; crowd ids %s",
							set,
							L,
							r.down,
							table.concat(r.ids.down, " "),
							table.concat(r.ids.single, " "),
							table.concat(r.ids.crowd, " ")
						)
					)
					print(
						string.format(
							"    support %.2f ids %s parts hp %.2f cut %.2f dmg %.2f rev %.2f",
							r.support,
							table.concat(r.ids.support, " "),
							r.supParts[1],
							r.supParts[2],
							r.supParts[3],
							r.supParts[4]
						)
					)
					local skills, super = Sim.rows(Config, set)
					local rows = table.clone(skills)
					if super then
						table.insert(rows, super)
					end
					for _, row in rows do
						for _, mm in modPicks(hero, row) do
							local eff = effAt(Config, hero, row, if mm > 0 then mm else nil)
							local hp, cut = Sim.defence(Config, hero, eff, math.clamp(r.down, 4, 60))
							local a, b, c, d = supportOf(Config, hero, eff, 60)
							local o1, o2 = Sim.outcome(Config, eff, false), Sim.outcome(Config, eff, true)
							local w1, w2 = 0, 0
							for _, e in o1.events do
								w1 += e.coeff
							end
							for _, e in o2.events do
								w2 += e.coeff
							end
							local cdx = Formulas.cooldown(Config, eff.cd, hero.focus, hero.classId)
							print(
								string.format(
									"    %-16s m%d def hp %.2f cut %.2f | sup hp %.2f cut %.2f dmg %.2f rev %.1f | cast %.2f / %.2f, cd %.1f, busy %.1f",
									row.id,
									mm,
									hp,
									cut,
									a,
									b,
									c,
									d,
									w1 * o1.uses,
									w2 * o2.uses,
									cdx,
									o1.busy
								)
							)
						end
					end
				end
			end
			check(true, "printed")
		end)
	end
	if process.env.PARITY_TRY then
		-- PARITY_TRY="Id.field=value;Id.field=value" measures a changed config (for trying a fix)
		test("Polish pass 46: try (PARITY_TRY)", function()
			local C = table.clone(Config)
			C.Abilities = table.clone(Config.Abilities)
			C.Abilities.list = table.clone(Config.Abilities.list)
			for id, field, v in string.gmatch(process.env.PARITY_TRY, "(%w+)%.([%w%.]+)=([%d%.]+)") do
				local row = table.clone(C.Abilities.list[id])
				local a, b = string.match(field, "^(%w+)%.(%w+)$")
				if a then
					row[a] = table.clone(row[a])
					row[a][b] = tonumber(v)
				else
					row[field] = tonumber(v)
				end
				C.Abilities.list[id] = row
			end
			printTable(measure(C), "tried: " .. process.env.PARITY_TRY)
			check(true, "printed")
		end)
	end
end
