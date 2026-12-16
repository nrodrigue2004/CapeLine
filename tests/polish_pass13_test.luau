-- The thirteenth polish pass (2026-11-24): balance across every power path. tests/balance_sim.luau measures each path
-- at levels 5, 15, 25 and 40 with a typical build and typical gear (single-target and crowd damage a second, boss
-- time to kill, effective health, control and mobility), and these tests pin the band every path must stay in for
-- its role, plus each fix's numbers. The list is notes/Polish Pass.md ("Thirteenth pass"). Called from
-- tests/run.luau:
--   require("./polish_pass13_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 13" runs just these; BALANCE_REPORT=1 prints the whole table.
--
-- The band, by role (each ratio is to the median of the whole roster at that level, then to the archetype's own):
-- * Rogue (the single-target role): single-target damage within 0.75 to 1.25 of the Rogue median
-- * every other archetype: damage (the geometric mean of single and crowd) within 0.75 to 1.25 of its archetype's
--   median
-- * Powerhouse and Shapeshifter (the tough roles): effective health within 0.65 to 1.8 of the archetype's median
-- * Mystic (the control role): control or effective health at 0.75 of the roster median or better
-- * no trap: overall (the geometric mean of damage and effective health) at 0.6 or better, and never both damage and
--   effective health under 0.8
-- * nobody best at everything: never single, crowd and effective health all at 1.25 or more
-- * from level 25: one super cast's worth within 0.65 to 1.6 of the median

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local process = require("@lune/process")
	local Sim = require("./balance_sim")
	local A = Config.Abilities.list

	local cache: any = nil
	local function tab(): any
		if not cache then
			cache = Sim.table(Config)
		end
		return cache
	end

	local KEYS = { "single", "crowd", "ehp", "control", "mobility", "superSingle", "superCrowd" }
	-- each path's ratios to the roster median at a level: s, c, e, k, m, d (damage) and sup (super)
	local function ratios(L: number): { [string]: any }
		local rows = tab()[L]
		local med = {}
		for _, key in KEYS do
			local l = {}
			for _, r in rows do
				table.insert(l, r[key])
			end
			med[key] = Sim.median(l)
		end
		local R = {}
		for set, r in rows do
			local x = {
				s = r.single / med.single,
				c = r.crowd / med.crowd,
				e = r.ehp / med.ehp,
				k = r.control / med.control,
				m = r.mobility / med.mobility,
			}
			x.d = math.sqrt(x.s * x.c)
			x.sup = if med.superSingle > 0
				then math.sqrt(r.superSingle / med.superSingle * r.superCrowd / med.superCrowd)
				else 1
			R[set] = x
		end
		return R
	end

	local function archMedian(R: any, cls: string, key: string): number
		local l = {}
		for _, set in Config.Classes[cls].paths do
			table.insert(l, R[set][key])
		end
		return Sim.median(l)
	end

	if process.env.BALANCE_REPORT then
		test("Polish pass 13: the balance report (BALANCE_REPORT=1)", function()
			for _, L in Sim.LEVELS do
				local R = ratios(L)
				print(string.format("\n== Level %d (ratios to the roster median; ttk in seconds)", L))
				print(
					"archetype    path         single  crowd    ehp   ctrl    mob  super   ttk fly/tank/duel/brute  dps single, crowd"
				)
				for _, cls in Config.Classes.order do
					for _, set in Config.Classes[cls].paths do
						local x, r = R[set], tab()[L][set]
						print(
							string.format(
								"%-12s %-11s %6.2f %6.2f %6.2f %6.2f %6.2f %6.2f   %4.0f/%4.0f/%4.0f/%4.0f      %6.0f, %6.0f",
								cls,
								set,
								x.s,
								x.c,
								x.e,
								x.k,
								x.m,
								x.sup,
								r.ttk.flyer or 0,
								r.ttk.tank or 0,
								r.ttk.duelist or 0,
								r.ttk.brute or 0,
								r.single,
								r.crowd
							)
						)
					end
				end
			end
			check(true, "printed")
		end)
	end

	for _, L in Sim.LEVELS do
		test(
			string.format(
				"Polish pass 13: every path inside its role's damage and toughness band at level %d",
				L
			),
			function()
				local R = ratios(L)
				for _, cls in Config.Classes.order do
					local md, ms, me =
						archMedian(R, cls, "d"), archMedian(R, cls, "s"), archMedian(R, cls, "e")
					for _, set in Config.Classes[cls].paths do
						local x = R[set]
						if cls == "Rogue" then
							local q = x.s / ms
							check(
								q >= 0.75 and q <= 1.25,
								string.format("L%d %s single %.2f of the Rogue median", L, set, q)
							)
						else
							local q = x.d / md
							check(
								q >= 0.75 and q <= 1.25,
								string.format("L%d %s damage %.2f of the %s median", L, set, q, cls)
							)
						end
						if cls == "Powerhouse" or cls == "Shapeshifter" then
							local q = x.e / me
							check(
								q >= 0.65 and q <= 1.8,
								string.format("L%d %s effective health %.2f of the %s median", L, set, q, cls)
							)
						end
						if cls == "Mystic" then
							check(
								math.max(x.k, x.e) >= 0.75,
								string.format(
									"L%d %s control %.2f, health %.2f: a Mystic brings one",
									L,
									set,
									x.k,
									x.e
								)
							)
						end
					end
				end
			end
		)
	end

	test("Polish pass 13: no path is a trap and no path is best at everything, at every level", function()
		for _, L in Sim.LEVELS do
			for set, x in ratios(L) do
				local overall = math.sqrt(x.d * x.e)
				check(overall >= 0.6, string.format("L%d %s overall %.2f (a trap)", L, set, overall))
				check(
					not (x.d < 0.8 and x.e < 0.8),
					string.format("L%d %s damage %.2f and health %.2f both low", L, set, x.d, x.e)
				)
				check(
					not (x.s >= 1.25 and x.c >= 1.25 and x.e >= 1.25),
					string.format("L%d %s best at everything (%.2f, %.2f, %.2f)", L, set, x.s, x.c, x.e)
				)
			end
		end
	end)

	test(
		"Polish pass 13: every super's cast is worth 0.65 to 1.6 of the median at levels 25 and 40",
		function()
			for _, L in { 25, 40 } do
				for set, x in ratios(L) do
					check(x.sup >= 0.65 and x.sup <= 1.6, string.format("L%d %s super %.2f", L, set, x.sup))
				end
			end
		end
	)

	test(
		"Polish pass 13: every skill lands in some best build (no dead picks; Weightless is pure travel)",
		function()
			local seen = {}
			for _, L in Sim.LEVELS do
				for _, r in tab()[L] do
					for _, list in { r.singleIds, r.crowdIds, r.ehpIds, r.controlIds } do
						for _, id in list or {} do
							seen[id] = true
						end
					end
				end
			end
			local travelOnly = { Weightless = true }
			for _, set in Config.Abilities.sets do
				for _, r in (Sim.rows(Config, set)) do
					check(
						seen[r.id] or travelOnly[r.id],
						string.format("%s %s is in no build at any level", set, r.id)
					)
				end
			end
		end
	)

	-- the fixes' numbers (old in a comment); the band tests above are why each one is where it is
	local function at(id: string, path: { any }): any
		local v = A[id]
		for _, k in path do
			v = if type(v) == "table" then v[k] else nil
		end
		return v
	end
	local function pins(name: string, list: { { any } })
		test("Polish pass 13: " .. name, function()
			for _, p in list do
				local id, path, want = p[1], p[2], p[3]
				local got = at(id, path)
				check(
					type(got) == "number" and math.abs(got - want) < 1e-9,
					string.format(
						"%s.%s = %s, want %s",
						id,
						table.concat(path, "."),
						tostring(got),
						tostring(want)
					)
				)
			end
		end)
	end
	local function extra(id: string, key: string): number?
		for _, e in A[id].extra or {} do
			if e[1] == key then
				return e[2]
			end
		end
		return nil
	end

	pins("1 summons hit for less (Nature and Dark were best at everything, and the top borrow)", {
		{ "SproutBrood", { "minionCoeff" }, 0.12 }, -- 0.45
		{ "SproutBrood", { "cap", "set", "minionCoeff" }, 0.18 }, -- 0.75
		{ "UmbralLegion", { "minionCoeff" }, 0.12 }, -- 0.45
		{ "UmbralLegion", { "cap", "set", "minionCoeff" }, 0.2 }, -- 0.6
		{ "Nightfall", { "minionCoeff" }, 0.22 }, -- 0.5
		{ "ElderwoodRising", { "minionCoeff" }, 0.6 }, -- 0.9
	})
	pins(
		"2 the Size path's Grow then Shrink stack and the giant's swipe trimmed (Colossus was best at everything)",
		{
			{ "Grow", { "value" }, 0.3 }, -- kept (nate's Size rework: 30% less damage taken)
			{ "Grow", { "cd" }, 34 }, -- 26
			{ "Grow", { "heal" }, 0.05 }, -- 0.15
			{ "Grow", { "cap", "set", "heal" }, 0.1 }, -- 0.3
			{ "ShrinkDodge", { "cd" }, 34 }, -- 30
			{ "ShrinkDodge", { "tinyBonus" }, 0.05 }, -- 0.1 (shapeshifter_test: tiny hits a little harder)
			{ "ShrinkDodge", { "cap", "set", "tinyBonus" }, 0.25 }, -- 0.4
			{ "ShrinkDodge", { "formDur" }, 25 }, -- kept (nate's playtest ask: Shrink lasts)
			{ "CarToss", { "coeff" }, 1.95 }, -- 2.4
			{ "BoulderFist", { "coeff" }, 1.55 }, -- 2.2
			{ "GiantSwipe", { "coeff" }, 0.6 }, -- 0.7
			{ "GiantSwipe", { "cone" }, 120 }, -- 140
		}
	)
	test("Polish pass 13: 2b Grow's power, Shrink's dodge and Long Shrink", function()
		check(extra("Grow", "power") == 0.45, "Grow power kept at 0.45 (nate's Size rework)")
		check(
			extra("ShrinkDodge", "evade") == 0.3,
			"Shrink evade 0.3 (was 0.4; shapeshifter_test keeps 0.3 to 0.5)"
		)
		local add = A.ShrinkDodge.mods[1].add
		check(add and add.formDur == 5, "Long Shrink +5 s (was +10)")
		local h = A.GiantSwipe.hits
		check(h[1] == 0.6 and h[2] == 0.6 and h[3] == 0.9, "the giant's swipe string 0.6, 0.6, 0.9")
	end)
	test(
		"Polish pass 13: 3 form supers' power buffs cut (one cast was worth 2 to 4 times the median)",
		function()
			check(extra("TitanForm", "power") == 0.15, "Titan Form power 0.15 (was 0.5)")
			check(extra("ChimeraStampede", "power") == 0.15, "Chimera Stampede power 0.15 (was 0.4)")
			check(extra("SiegeMode", "power") == 0.25, "Siege Mode power 0.25 (was 0.4)")
			check(extra("MechSuit", "power") == 0.15, "Mech Suit power 0.15 (was 0.25)")
			check(extra("ApexRampage", "attackSpeed") == 0.1, "Apex Rampage attack speed 0.1 (was 0.5)")
		end
	)
	pins("3b form supers' hits", {
		{ "ApexRampage", { "value" }, 0.1 }, -- 0.5
		{ "ApexRampage", { "coeff" }, 0.25 }, -- 0.35 (shapeshifter_test: the super out-damages 3 skills)
		{ "ApexRampage", { "endCoeff" }, 2.8 }, -- 3.0
		{ "ChimeraStampede", { "coeff" }, 0.25 }, -- 0.35
		{ "ChimeraStampede", { "endCoeff" }, 3.5 }, -- 4.5
		{ "MechSuit", { "coeff" }, 0.25 }, -- 0.6
	})
	pins("4 weak supers hit harder (their cast was worth under 0.65 of the median)", {
		{ "Dawnburst", { "coeff" }, 5.5 }, -- 3.5
		{ "BlizzardDome", { "coeff" }, 0.75 }, -- 0.5
		{ "MeteorLeap", { "coeff" }, 5.2 }, -- 4.5
		{ "HeavenfallBeam", { "coeff" }, 5.4 }, -- 4.8
		{ "ThunderDrop", { "coeff" }, 4.8 }, -- 4.0
		{ "Tsunami", { "coeff" }, 4.8 }, -- 4.0
		{ "Singularity", { "endCoeff" }, 4.6 }, -- 4.0
		{ "PsychicStorm", { "endCoeff" }, 4.6 }, -- 4.0
		{ "HeavenSplitter", { "coeff" }, 4.8 }, -- 4.2
	})
	pins("5 Tide's damage up (half the Elemental median at every level)", {
		{ "Riptide", { "coeff" }, 0.55 }, -- 0.2
		{ "Riptide", { "duration" }, 4 }, -- 3
		{ "BubblePrison", { "coeff" }, 0.8 }, -- 0.4
		{ "Geyser", { "coeff" }, 2.0 }, -- 1.4
		{ "WaveSurf", { "trail" }, 0.35 }, -- 0.2
	})
	pins("6 Frost's damage up (0.62 of the Elemental median at 40)", {
		{ "FrostNova", { "coeff" }, 1.5 }, -- 1.0
		{ "Shatter", { "coeff" }, 2.8 }, -- 2.2
		{ "Shatter", { "cap", "set", "splash" }, 0.75 }, -- 0.5
		{ "FreezeBeam", { "coeff" }, 0.5 }, -- 0.35
		{ "RimeBreath", { "coeff" }, 0.18 }, -- 0.12
	})
	pins("7 Light, Pulse, Mind and Reality damage up (the low Mystics; Pulse and Reality were traps)", {
		{ "PrismBeam", { "coeff" }, 1.72 }, -- 1.0, 1.5 before the Awakening max 250 (2026-12-16)
		{ "Flash", { "coeff" }, 0.5 }, -- 0.3
		{ "HaloBlades", { "coeff" }, 0.35 }, -- 0.3
		{ "GravityWell", { "coeff" }, 0.3 }, -- 0.2
		{ "Repulse", { "coeff" }, 1.5 }, -- 1.2, 1.4 before the Awakening max 250 (2026-12-16; its Aftershock echo 0.5 -> 0.3 so level 40 stays put)
		{ "Telekinesis", { "coeff" }, 2.3 }, -- 2.0
		{ "RubberReality", { "coeff" }, 0.6 }, -- 0.45
		{ "FlipPanel", { "coeff" }, 0.28 }, -- 0.2
		{ "SketchDrop", { "coeff" }, 1.7 }, -- 1.5
		{ "GlitchSlice", { "coeff" }, 1.0 }, -- 0.9
	})
	pins("8 Earth's hits up", {
		{ "StonePillar", { "coeff" }, 1.4 }, -- 1.2
		{ "MudWave", { "coeff" }, 1.3 }, -- 1.1
		{ "VineSnare", { "coeff" }, 0.4 }, -- 0.3
	})
	pins("9 Beast's heal less often (its health was over the Powerhouse band)", {
		{ "WildMend", { "value" }, 0.06 }, -- kept (nate: 6% x 5 = 30%)
		{ "WildMend", { "cd" }, 28 }, -- 20
		{ "PrimalRoar", { "coeff" }, 1.2 }, -- 0.9
	})
	pins("10 the tanks Titan and Juggernaut: tougher guards, harder hits", {
		{ "Brace", { "duration" }, 4.5 }, -- 3
		{ "Brace", { "value" }, 0.5 }, -- 0.4
		{ "IronHide", { "value" }, 0.45 }, -- 0.35
		{ "Challenge", { "value" }, 0.3 }, -- 0.2
		{ "Unstoppable", { "coeff" }, 1.4 }, -- 1.2
		{ "GirderSwing", { "coeff" }, 2.0 }, -- 1.8
		{ "Bulldoze", { "coeff" }, 1.0 }, -- 0.8
		{ "Haymaker", { "coeff" }, 3.6 }, -- 3.0
	})
	test(
		"Polish pass 13: 11 Morph's forms: the Ramhorn tougher, its gore and the tendrils narrower",
		function()
			check(Config.Morph.forms.ramhorn.basic.hits[1] == 1.25, "the Ramhorn's gore 1.25 (was 1.4)")
			check(extra("RamhornCharge", "mitigation") == 0.3, "Ramhorn mitigation 0.3 (was 0.2)")
			check(A.TendrilLash.cone == 110, "Tendril Lash cone 110 (was 130)")
			local pa = A.ProwlerShift.extra[2]
			check(pa and pa[2] == 0.2, "Prowler attack speed 0.2 (was 0.3)")
			check(A.ManyArms.value == 0.3, "Many Arms 0.3 (was 0.2)")
		end
	)
	pins("12 Mimic's own hits up (0.52 of the Shapeshifter median at 5)", {
		{ "LiquidSlide", { "coeff" }, 0.8 }, -- 0.55
		{ "MaterialSkin", { "coeff" }, 0.9 }, -- 0.6
		{ "BladeArms", { "coeff" }, 1.9 }, -- 1.4
		{ "EchoShot", { "coeff" }, 1.4 }, -- 1.2
		{ "QuicksilverJab", { "coeff" }, 0.75 }, -- 0.6, 0.7 before the Awakening max 250 (2026-12-16)
	})
	pins("13 Gadgeteer: the turret down, its own hits up", {
		{ "TurretDrop", { "coeff" }, 0.3 }, -- 0.4
		{ "GrappleYank", { "coeff" }, 1.1 }, -- 0.8
		{ "ShockMines", { "coeff" }, 1.8 }, -- 1.6
	})
	pins("14 Shadow: the clones trimmed, Wall Run Strike under Night Mark", {
		{ "ShadowClones", { "coeff" }, 0.28 }, -- 0.35
		{ "WallRunStrike", { "endCoeff" }, 1.2 }, -- 1.4
	})
	pins("15 dead picks made worth a slot (Overcharge, Quickening were in no build)", {
		{ "Overcharge", { "value" }, 0.4 }, -- 0.25
		{ "Overcharge", { "duration" }, 10 }, -- 6
		{ "Quickening", { "value" }, 0.3 }, -- 0.2
	})
	pins("16 strictly-worse skills raised to their path-mates", {
		{ "PressureFront", { "coeff" }, 1.5 }, -- 1.2
		{ "RepelWave", { "coeff" }, 1.3 }, -- 1.1
		{ "PrimedPitch", { "coeff" }, 1.5 }, -- 1.3
		{ "ChainLightning", { "coeff" }, 1.35 }, -- 1.2
		{ "DilationDome", { "coeff" }, 0.22 }, -- 0.15
		{ "ThousandCuts", { "coeff" }, 0.45 }, -- 0.35
		{ "TrickShot", { "coeff" }, 2.0 }, -- 1.8 (2.0 is the Rogue skill ceiling, rogue_rework_test)
	})
	pins("17 Burn Bright's detonations trimmed (Energy over the band at 40)", {
		{ "BurnBright", { "value" }, 0.35 }, -- 0.45
		{ "BurnBright", { "cap", "set", "value" }, 0.55 }, -- 0.75
	})
	pins("18 Fire's Heat Haze lasts and hides more (Fire was a trap at 40)", {
		{ "HeatHaze", { "value" }, 0.4 }, -- 0.3
		{ "HeatHaze", { "duration" }, 6 }, -- 5
	})
	pins("19 Volt's Static Field trimmed after Chain Lightning's rise", {
		{ "StaticField", { "coeff" }, 0.22 }, -- 0.3
	})
end
