-- The fourteenth polish pass (2026-11-24): balance and feel of the 40 weapons and of gear, the follow-up to pass 13.
-- tests/balance_sim.luau (Sim.weaponMeasure) puts every weapon's whole kit (its M1 and Z X C V, ranked like skills)
-- on one neutral hero with typical gear at levels 5, 15, 25 and 40: single-target and crowd damage a second (weapon
-- moves keep their own numbers, no Combat.powerDamage), effective health from the kit's own guards (mitigation,
-- resist, stuns on the attacker), the cover it gives allies and its control. These tests pin the band every weapon
-- stays in, the rule that nothing sold for Robux is stronger than what is earned, and each fix's numbers. The list is
-- notes/Polish Pass.md ("Fourteenth pass"). Called from tests/run.luau:
--   require("./polish_pass14_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 14" runs just these; BALANCE_REPORT=1 prints the weapon table, the gear sets and the borrow
-- report.
--
-- The band (each ratio is to the median of the earned weapons, Rack and free, at that level):
-- * every earned weapon: damage (the geometric mean of single and crowd) within 0.75 to 1.25
-- * every sold weapon (Exotic, Robux only; CLAUDE.md rule 4 "nothing sold changes stats"): damage at or under the
--   earned median, and single, crowd and damage each at or under the earned band's top, at every level and with
--   only M1 and Z open
-- * shields (they block): effective health 1.1 or more, and damage x effective health (their blocking credited) 0.9+
-- * no dead pick: damage x effective health 0.85 or more for every weapon
-- * no move strictly worse than another on its weapon, and every held move (a channel or a 0.4 s+ wind-up) beats
--   the weapon's own M1 for the time it holds the hero
-- * the Epic 2-piece sets (+8% to five paths' powers) keep those paths inside pass 13's archetype band

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local process = require("@lune/process")
	local Sim = require("./balance_sim")
	local AbilityRules = require("../src/shared/AbilityRules")
	local W = Config.Weapons
	local A = Config.Abilities.list

	local NAMES = {}
	for _, w in W.list do
		NAMES[w[1]] = w[3]
	end

	local cache: any = nil
	local function tab(): any
		if not cache then
			cache = Sim.weaponTable(Config)
		end
		return cache
	end
	local starter: any = nil
	local function starterTab(): any
		if not starter then
			starter = Sim.weaponTable(Config, { 5 }, 1)
		end
		return starter
	end

	-- ratios to the earned weapons' median: { [id] = { s, c, d, e, ally, k } }
	local function ratios(rows: any): any
		local s, c, d, e, k = {}, {}, {}, {}, {}
		for id, r in rows do
			if not Sim.weaponSold(Config, id) then
				table.insert(s, r.single)
				table.insert(c, r.crowd)
				table.insert(d, math.sqrt(r.single * r.crowd))
				table.insert(e, r.ehp)
				table.insert(k, r.control)
			end
		end
		local ms, mc, md, me, mk = Sim.median(s), Sim.median(c), Sim.median(d), Sim.median(e), Sim.median(k)
		local R = {}
		for id, r in rows do
			R[id] = {
				s = r.single / ms,
				c = r.crowd / mc,
				d = math.sqrt(r.single * r.crowd) / md,
				e = r.ehp / me,
				ally = r.allyCut,
				k = if mk > 0 then r.control / mk else 1,
				sold = Sim.weaponSold(Config, id),
			}
		end
		return R
	end

	local function family(id: number): string
		for _, w in W.list do
			if w[1] == id then
				return w[2]
			end
		end
		return ""
	end

	if process.env.BALANCE_REPORT then
		test("Polish pass 14: the weapon balance report (BALANCE_REPORT=1)", function()
			for _, L in Sim.LEVELS do
				local R = ratios(tab()[L])
				print(
					string.format(
						"\n== Weapons at level %d (ratios to the earned median; $ = sold for Robux)",
						L
					)
				)
				print("id  weapon             single  crowd  damage   ehp  ally  ctrl   M1 single/crowd")
				local ids = {}
				for id in R do
					table.insert(ids, id)
				end
				table.sort(ids, function(a, b)
					return R[a].d > R[b].d
				end)
				for _, id in ids do
					local x, r = R[id], tab()[L][id]
					print(
						string.format(
							"%2d  %-16s %s %6.2f %6.2f %6.2f %6.2f %5.2f %5.2f   %.2f/%.2f",
							id,
							NAMES[id],
							if x.sold then "$" else " ",
							x.s,
							x.c,
							x.d,
							x.e,
							x.ally,
							x.k,
							r.basicSingle / (r.single / x.s),
							r.basicCrowd / (r.crowd / x.c)
						)
					)
				end
			end
			-- the Epic 2-piece sets (+8% with the set's powers) and the borrowed skill (crossMax, nate's call: reported)
			local G = Config.Gear
			for _, L in { 25, 40 } do
				local PT = Sim.table(Config, { L })[L]
				print(
					string.format(
						"\n== Gear sets at level %d (damage to the archetype median, bare -> 2-piece)",
						L
					)
				)
				for _, name in G.setOrder do
					local p = G.sets[name].power
					local cls = AbilityRules.archetypeOf(Config, p) :: string
					local l = {}
					for _, set in Config.Classes[cls].paths do
						table.insert(l, math.sqrt(PT[set].single * PT[set].crowd))
					end
					local med = Sim.median(l)
					local d = math.sqrt(PT[p].single * PT[p].crowd) / med
					print(
						string.format(
							"%-12s %-6s %.2f -> %.2f",
							name,
							p,
							d,
							d * (1 + G.sets[name].two.damage)
						)
					)
				end
				print(
					string.format(
						"\n== Borrowing one skill at level %d (single target, best foreign skill)",
						L
					)
				)
				for _, set in Config.Abilities.sets do
					local ratio, id = Sim.borrow(Config, set, L, 6)
					print(string.format("%-12s x%.2f %s", set, ratio, tostring(id)))
				end
			end
		end)
	end

	test(
		"Polish pass 14: every earned weapon's damage inside 0.75-1.25 of the earned median at 5, 15, 25, 40",
		function()
			for _, L in Sim.LEVELS do
				for id, x in ratios(tab()[L]) do
					if not x.sold then
						check(
							x.d >= 0.75 and x.d <= 1.25,
							string.format("L%d %s damage %.2f inside 0.75-1.25", L, NAMES[id], x.d)
						)
					end
				end
			end
		end
	)

	test("Polish pass 14: nothing sold is stronger than the earned weapons, at every level", function()
		local sold = 0
		for _, L in Sim.LEVELS do
			local R = ratios(tab()[L])
			local top = 0
			for _, x in R do
				if not x.sold then
					top = math.max(top, x.d)
				end
			end
			top = math.min(top, 1.25)
			for id, x in R do
				if x.sold then
					sold += 1
					check(
						x.d <= 1.0,
						string.format(
							"L%d %s (Robux) damage %.2f at or under the earned median",
							L,
							NAMES[id],
							x.d
						)
					)
					check(
						x.s <= top and x.c <= top and x.d <= top,
						string.format(
							"L%d %s (Robux) single %.2f, crowd %.2f under the earned band's top %.2f",
							L,
							NAMES[id],
							x.s,
							x.c,
							top
						)
					)
				end
			end
		end
		check(sold == 6 * #Sim.LEVELS, "the six Exotic weapons are all measured (" .. sold .. ")")
		-- a new weapon's first kit (M1 and Z, before Mastery opens the rest)
		for id, x in ratios(starterTab()[5]) do
			if x.sold then
				check(
					x.s <= 1.25 and x.c <= 1.25 and x.d <= 1.0,
					string.format("%s (Robux) with M1 and Z only: %.2f/%.2f/%.2f", NAMES[id], x.s, x.c, x.d)
				)
			end
		end
	end)

	test(
		"Polish pass 14: shields' blocking is credited and they still hit; no weapon is a dead pick",
		function()
			for _, L in Sim.LEVELS do
				for id, x in ratios(tab()[L]) do
					local overall = math.sqrt(x.d * (x.e + x.ally))
					if family(id) == "shield" then
						check(x.e >= 1.1, string.format("L%d %s guards (ehp %.2f)", L, NAMES[id], x.e))
						check(overall >= 0.9, string.format("L%d %s overall %.2f", L, NAMES[id], overall))
					end
					check(
						overall >= 0.85,
						string.format("L%d %s is no dead pick (overall %.2f)", L, NAMES[id], overall)
					)
				end
			end
		end
	)

	local function sum(o: any): number
		local w = 0
		for _, e in o.events do
			w += e.coeff
		end
		return w
	end

	test("Polish pass 14: no weapon move strictly worse than another on the same weapon", function()
		local hero = Sim.weaponHero(Config, 25)
		for _, id in W.playable do
			local skills = Sim.weaponRows(Config, id)
			local info = {}
			for _, r in skills do
				local eff = AbilityRules.effective(Config, r.id, hero.skillRank, nil)
				local os, oc = Sim.outcome(Config, eff, false), Sim.outcome(Config, eff, true)
				local hp, cut = Sim.defence(Config, hero, eff)
				table.insert(info, {
					r = r,
					s = sum(os),
					c = sum(oc),
					cc = oc.cc,
					tr = Sim.travel(eff),
					def = hp + cut,
					reach = (r.range or 0) + (r.radius or 0),
					busy = os.busy,
				})
			end
			for _, a in info do
				for _, b in info do
					if a ~= b and a.s > 0 then
						local worse = b.r.cd <= a.r.cd
							and b.s >= a.s
							and b.c >= a.c
							and b.cc >= a.cc - 0.05
							and b.tr >= a.tr
							and b.def >= a.def
							and b.reach >= a.reach
							and b.busy <= a.busy + 0.05
						check(
							not worse,
							NAMES[id]
								.. ": "
								.. a.r.name
								.. " is no worse than "
								.. b.r.name
								.. " in every way"
						)
					end
				end
			end
		end
	end)

	test(
		"Polish pass 14: held moves (channels, wind-ups) beat the weapon's own M1 for the time they hold you",
		function()
			local hero = Sim.weaponHero(Config, 25)
			for _, id in W.playable do
				local skills, basic = Sim.weaponRows(Config, id)
				local be = AbilityRules.effective(Config, basic.id, 1)
				local steps = if be.hits then #be.hits else 1
				local ms, mc = 0, 0
				for s = 1, steps do
					ms += sum(Sim.outcome(Config, be, false, s))
					mc += sum(Sim.outcome(Config, be, true, s))
				end
				ms /= steps * be.cd
				mc /= steps * be.cd
				for _, r in skills do
					if (r.coeff or 0) > 0 and (r.channel or (r.cast or 0) >= 0.4) then
						local eff = AbilityRules.effective(Config, r.id, hero.skillRank, nil)
						local os, oc = Sim.outcome(Config, eff, false), Sim.outcome(Config, eff, true)
						local ps = sum(os) / math.max(0.4, os.busy)
						local pc = sum(oc) / math.max(0.4, oc.busy)
						check(
							ps >= ms * 1.15 and pc >= mc * 1.15,
							string.format(
								"%s %s: x%.2f single, x%.2f crowd of the M1 a second",
								NAMES[id],
								r.name,
								ps / ms,
								pc / mc
							)
						)
					end
				end
			end
		end
	)

	test("Polish pass 14: the Epic 2-piece sets keep their five paths inside the archetype band", function()
		local G = Config.Gear
		local seen = 0
		for _, L in { 25, 40 } do
			local PT = Sim.table(Config, { L })[L]
			for _, name in G.setOrder do
				local row = G.sets[name]
				check(row.two.damage == 0.08, name .. " 2-piece +8% kept (the spec's number)")
				local cls = AbilityRules.archetypeOf(Config, row.power) :: string
				local l = {}
				for _, set in Config.Classes[cls].paths do
					table.insert(l, math.sqrt(PT[set].single * PT[set].crowd))
				end
				local d = math.sqrt(PT[row.power].single * PT[row.power].crowd) / Sim.median(l)
				check(
					d * (1 + row.two.damage) <= 1.25,
					string.format(
						"L%d %s with %s's 2-piece %.2f inside the band",
						L,
						row.power,
						name,
						d * 1.08
					)
				)
				seen += 1
			end
		end
		check(seen == 10, "five sets at two levels")
	end)

	-- each fix's numbers (old values in the comments; notes/Polish Pass.md "Fourteenth pass")
	local function row(id: number, name: string): any
		for _, r in W.skills[id] do
			if r.name == name then
				return r
			end
		end
		return nil
	end
	local function pins(label: string, list: { any })
		test("Polish pass 14: " .. label, function()
			for _, p in list do
				local r = row(p[1], p[2])
				check(r ~= nil, NAMES[p[1]] .. " has " .. p[2])
				if r then
					local v = r[p[3]]
					if type(p[4]) == "table" then
						local same = type(v) == "table" and #v == #p[4]
						if same then
							for i, x in p[4] do
								same = same and math.abs(v[i] - x) < 1e-9
							end
						end
						check(same, p[2] .. " " .. p[3] .. " as set")
					else
						check(
							v == p[4],
							string.format("%s %s = %s (is %s)", p[2], p[3], tostring(p[4]), tostring(v))
						)
					end
				end
			end
		end)
	end
	pins("1 Trick Cards (Robux) back under the earned median (was 1.24 single, 1.12-1.25 damage)", {
		{ 39, "Card Flick", "coeff", 0.34 }, -- 0.42
		{ 39, "Fanned Deal", "coeff", 1.2 }, -- 1.3
		{ 39, "Sticky Aces", "delayCoeff", 1.2 }, -- 1.6
		{ 39, "Card Wall", "coeff", 1.32 }, -- 1.6, 1.5 before the Awakening max 250 (2026-12-16)
		{ 39, "Card Storm", "coeff", 0.3 }, -- 0.5
		{ 39, "Card Storm", "endCoeff", 1.0 }, -- 1.4
	})
	pins("2 War Fan (Robux) under the earned median (was 1.09-1.10)", {
		{ 33, "Fan Strikes", "coeff", 0.48 }, -- 0.55
		{ 33, "Fan Strikes", "hits", { 0.48, 0.48, 0.57, 0.88 } }, -- 0.55, 0.55, 0.65, 1
		{ 33, "Wind Slash", "coeff", 1.22 }, -- 1.6, 1.3 before the Awakening max 250 (2026-12-16)
		{ 33, "Gust", "coeff", 1.3 }, -- 1.4
		{ 33, "Typhoon", "coeff", 0.45 }, -- 0.55
	})
	pins("3 Rope Dart (Robux) under the earned median (was 1.11 at 5); Long Spin over its M1", {
		{ 35, "Dart Spin", "coeff", 0.42 }, -- 0.55
		{ 35, "Dart Spin", "hits", { 0.42, 0.42, 0.49, 0.77 } }, -- 0.55, 0.55, 0.65, 1
		{ 35, "Long Spin", "coeff", 0.4 }, -- 0.35
		{ 35, "Wrap and Pull", "coeff", 1.5 }, -- 1.3 (M1 and Z only sat over the band)
		{ 35, "Viper Snap", "coeff", 1.6 }, -- 1.7
		{ 35, "Serpent Strike", "coeff", 2.4 }, -- 2.6
	})
	pins("4 Chain Whip (Robux) crowd under the band's top (was 1.26 at 5, 1.31 with M1 and Z only)", {
		{ 32, "Lash Combo", "coeff", 0.48 }, -- 0.6
		{ 32, "Lash Combo", "hits", { 0.48, 0.48, 0.57, 0.88 } }, -- 0.6, 0.6, 0.7, 1.1
		{ 32, "Pull Lash", "coeff", 1.5 }, -- 1.3 (its first kit, M1 and Z, was all M1 crowd)
	})
	pins("5 Trident back inside the band (was 1.26-1.29)", {
		{ 37, "Riptide Return", "coeff", 1.1 }, -- 1.3
		{ 37, "Geyser Spike", "endCoeff", 0.9 }, -- 1.2
	})
	pins("6 Crossbow no longer a dead pick (was 0.71); Blast Bolt blasts", {
		{ 29, "Bolt Shot", "coeff", 0.8 }, -- 0.75
		{ 29, "Heavy Bolt", "coeff", 2.0 }, -- 1.8
		{ 29, "Net Bolt", "coeff", 1.3 }, -- 1.0
		{ 29, "Blast Bolt", "coeff", 1.8 }, -- 1.6
		{ 29, "Blast Bolt", "splash", 0.75 }, -- none
	})
	pins("7 Blaster Rifle's crowd up (the lowest ranged pick, 0.78)", {
		{ 27, "Scatter Round", "coeff", 1.6 }, -- 1.4
		{ 27, "Concussion Round", "splash", 0.5 }, -- none
	})
	pins("8 Tower Shield hits harder (damage 0.75 at the band's floor)", {
		{ 23, "Shield Shove", "coeff", 0.75 }, -- 0.65
		{ 23, "Shield Shove", "hits", { 0.75, 0.75, 0.85, 1.2 } }, -- 0.65, 0.65, 0.75, 1.05
		{ 23, "Ram", "coeff", 1.8 }, -- 1.5
		{ 23, "Fortress Slam", "coeff", 2.8 }, -- 2.5
	})
	pins("9-17 held moves beat their weapon's M1 (channels at or under the M1 a second)", {
		{ 17, "Whirlwind", "coeff", 0.38 }, -- 0.3
		{ 18, "Shred", "coeff", 0.36 }, -- 0.3
		{ 21, "Dragon Flurry", "coeff", 0.6 }, -- 0.45
		{ 21, "Whirl Chain", "coeff", 0.36 }, -- 0.3
		{ 20, "Spinning Strikes", "coeff", 0.42 }, -- 0.35
		{ 2, "Hundred Fists", "coeff", 0.42 }, -- 0.35
		{ 11, "Spin Cleave", "coeff", 0.55 }, -- 0.45
		{ 12, "Spinning Cleave", "coeff", 0.55 }, -- 0.45
		{ 16, "Windmill", "coeff", 0.42 }, -- 0.35
	})
	pins("18-19 strictly-worse moves raised to their weapon-mates", {
		{ 3, "Shockwave", "coeff", 1.9 }, -- 1.6 (Shock Punch's hit at a longer cooldown)
		{ 36, "Twin Rang", "coeff", 1.8 }, -- 1.5 (under Return Strike in every way)
	})
	test("Polish pass 14: 20 Volt trimmed so the Stormcaller 2-piece stays inside the band", function()
		check(A.DashStrike.coeff == 1.2, "Bolt Ride 1.2 (was 1.5)")
		check(A.StaticField.cd == 15, "Static Field cd 15 (was 12)")
		check(A.StaticField.coeff == 0.22 and A.ChainLightning.coeff == 1.35, "pass 13's Volt pins kept")
	end)
	test("Polish pass 14: looks, moves, prices and the sold list unchanged", function()
		local exotic = 0
		for _, w in W.list do
			if w[2] == "exotic" then
				exotic += 1
				check(string.sub(w[6], 1, 6) == "robux:", w[3] .. " still sold for Robux only")
			end
		end
		check(exotic == 6, "six Exotic weapons kept")
		for _, id in W.playable do
			check(#W.skills[id] == 5, NAMES[id] .. " keeps M1 and four moves")
		end
		check(Config.Abilities.crossMax == 2, "crossMax 2 kept (nate's call)")
	end)
end
