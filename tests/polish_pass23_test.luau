-- The twenty-third polish pass (2026-11-26): one robot toughness curve across the game. Pass 22 found that only the
-- robots at incidents, events and contracts followed the heroes' damage (IncidentPlan.squadMult); street, story
-- mission and side quest robots still gained 6% health a level (Formulas.enemyHealth) while a typical hero's damage
-- grows about 14 times from level 5 to 40, so they melted at high level and fights stopped meaning anything past 20.
-- Every robot now follows Formulas.robotScale (Config.Enemies.scale.curve): the old 6% a level up to 15, then the
-- typical hero's damage curve (Config.Boss.hp.curve, the one world bosses and breakables follow) to the power 0.9.
-- #0 is the band: a typical hero at the robot's level beats each robot kind (grunts, veterans, elites; every kind
-- in EnemySim) inside its tier's band at levels 5, 15, 25 and 40, and each robot's hits take a typical hero down in
-- about as long at every level. BALANCE_REPORT=1 prints the time-to-kill and time-to-down tables before and after.
-- The list is notes/Polish Pass.md ("Twenty-third pass"); the Studio checks are notes/Tasks.md 2600-2649. Called
-- from tests/run.luau:
--   require("./polish_pass23_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 23" runs just these.
--
-- The model (pass 20's to 22's): one hero at the median single-target damage a second of the 28 paths' typical
-- builds and gear (tests/balance_sim.luau Sim.typical) x UPTIME, less the robot's mitigation; its health the same
-- typical hero's. A robot's damage a second is measured in EnemySim against a hero standing 30 studs off (80 for
-- the Sniper, up in the air for a hunter) at level 20 and scales with its hit (dmgBase + dmgPerLevel x L).
-- "Before" is the same model with the curve row taken out (6% a level, pass 22's incident multiplier apart).
--
-- The tiers (a robot kind's base health, Config.Enemies): grunts up to 300 (street and squad robots: drones,
-- burglars, sneaks, divers, snipers, medics, bombers, the Mimic, swarms, toys, Salt Dogs), veterans 301 to 999 (the
-- heavies and leaders: Brute Bots, Anchors, Shield Bearers, Captains, Null Sentinels, Grapplers, turrets and
-- sentries), elites 1,000 and up (the boss tier: story and side quest villains and the evil twin, fought with a
-- mission's or chain's hpMult on top).

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local Formulas = require("../src/shared/Formulas")
	local BossMath = require("../src/shared/BossMath")
	local BossCinema = require("../src/shared/BossCinema")
	local EnemySim = require("../src/shared/EnemySim")
	local HeroicRules = require("../src/shared/HeroicRules")
	local NemesisMath = require("../src/shared/NemesisMath")
	local SidekickRules = require("../src/shared/SidekickRules")
	local IncidentPlan = require("../src/shared/IncidentPlan")
	local SideQuestPlan = require("../src/shared/SideQuestPlan")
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
	local SV = "src/server/Services/"

	local LEVELS = { 5, 15, 25, 40 }
	local UPTIME = 0.8
	-- seconds a typical hero alone takes to beat one robot of its own level (x1 health), by tier and level
	local BANDS = {
		grunt = { [5] = { 0.15, 1.7 }, [15] = { 0.06, 0.9 }, [25] = { 0.06, 0.9 }, [40] = { 0.06, 0.9 } },
		veteran = { [5] = { 1.5, 5.5 }, [15] = { 0.8, 3 }, [25] = { 0.8, 3 }, [40] = { 0.8, 3 } },
		elite = { [5] = { 8, 30 }, [15] = { 4, 15 }, [25] = { 4, 15 }, [40] = { 4, 15 } },
	}
	-- past the curve's start every robot keeps this share of its level 15 time to beat (the heroes keep a little of
	-- their growth as felt progress, never a melt: the old curve read 0.47 at 25 and 0.36 at 40)
	local KEEP = { 0.8, 1.0 }
	-- a robot's hits take the typical hero down in this share of its level 5 time at 15, 25 and 40
	local DOWN = { 0.75, 1.25 }

	local function before(): any
		local C = table.clone(Config)
		C.Enemies = table.clone(Config.Enemies)
		C.Enemies.scale = table.clone(Config.Enemies.scale)
		C.Enemies.scale.curve = nil
		C.Story = table.clone(Config.Story)
		C.Story.warframe = table.clone(Config.Story.warframe)
		C.Story.warframe.hp, C.Story.warframe.atLevel = 13500, 20
		return C
	end
	local OLD = before()

	local function dps(level: number): number
		return (Sim.typical(Config, level)) * UPTIME
	end
	local function heroHp(level: number): number
		local _, hp = Sim.typical(Config, level)
		return hp
	end

	-- every robot kind in the game, by base health
	local kinds = {}
	for k, e in Config.Enemies do
		if type(e) == "table" and e.hp and e.ai and e.on ~= false then
			table.insert(kinds, k)
		end
	end
	table.sort(kinds, function(a, b)
		return Config.Enemies[a].hp < Config.Enemies[b].hp
	end)
	local function tier(kind: string): string
		local hp = Config.Enemies[kind].hp
		return if hp <= 300 then "grunt" elseif hp < 1000 then "veteran" else "elite"
	end

	-- seconds a hero of heroLevel (the robot's level by default) takes to beat one robot of `kind` at `level`
	local function ttk(C: any, kind: string, level: number, heroLevel: number?): number
		local e = Config.Enemies[kind]
		return Formulas.enemyHealth(C, kind, level) / (dps(heroLevel or level) * (1 - (e.mitigation or 0)))
	end

	-- a robot's damage a second at level 20 on a hero standing in its reach (EnemySim, cached)
	local hitCache: { [string]: number } = {}
	local function robotDps20(kind: string): number
		if hitCache[kind] then
			return hitCache[kind]
		end
		local cfg = Config.Enemies[kind]
		local sim = EnemySim.new(Config, {
			heightAt = function(x: number, _z: number): number
				return if cfg.sea and x > -1000 then -40 else 0
			end,
			water = function(_x: number, y: number, _z: number): boolean
				return cfg.sea == true and y < Config.World.coast.waterY
			end,
		})
		local y0 = if cfg.sea then -30 else (if cfg.ai == "flyer" then 30 else 0)
		local ok, e = pcall(EnemySim.spawn, sim, kind, 0, y0, 0, 20)
		local total = 0
		if ok and e then
			local dist = if kind == "Sniper" then 80 else 30
			local hy = if cfg.hunter then 28 elseif cfg.sea then -36 else 3
			local hero = { id = 1, x = 0, y = hy, z = -dist, alive = true, lx = 0, lz = 1 }
			local t = 0
			while t < 30 do
				t += 0.1
				EnemySim.step(sim, t, { hero })
				for _, ev in EnemySim.drainEvents(sim) do
					if ev.k == "hit" and ev.hero == 1 then
						total += ev.damage
					end
				end
			end
		end
		hitCache[kind] = total / 30
		return hitCache[kind]
	end
	-- seconds one robot of `kind` at `level` takes to bring down a typical hero of that level (nil: it never hits)
	local function down(kind: string, level: number): number?
		local s = Config.Enemies.scale
		local d = robotDps20(kind) * (s.dmgBase + s.dmgPerLevel * level) / (s.dmgBase + s.dmgPerLevel * 20)
		return if d > 0 then heroHp(level) / d else nil
	end

	-- the median effective health of the 28 paths' typical heroes with their best defensive loadout (Sim.survival)
	local ehpCache: { [number]: number } = {}
	local function ehp(level: number): number
		if not ehpCache[level] then
			local list = {}
			for _, set in Config.Abilities.sets do
				table.insert(list, (Sim.survival(Config, Sim.hero(Config, set, level))))
			end
			ehpCache[level] = Sim.median(list)
		end
		return ehpCache[level]
	end

	local function report()
		print(
			"  [Robots23] typical hero: damage a second (x0.8 uptime), health; the robots' level scale before > after"
		)
		for _, L in { 5, 10, 15, 20, 25, 30, 35, 40, 45, 50 } do
			print(
				string.format(
					"  [Robots23]   level %2d: %5.0f a second, %5.0f health, robots x%.2f > x%.2f",
					L,
					dps(L),
					heroHp(L),
					Formulas.robotScale(OLD, L),
					Formulas.robotScale(Config, L)
				)
			)
		end
		for _, L in LEVELS do
			print(
				string.format(
					"  [Robots23]   level %2d: effective health with the best defensive loadout %5.0f (x%.1f its health)",
					L,
					ehp(L),
					ehp(L) / heroHp(L)
				)
			)
		end
		print(
			"  [Robots23] seconds to beat one robot alone at its level, before > after; seconds its hits take to down"
		)
		print("  [Robots23] the typical hero alone (standing in reach)")
		for _, kind in kinds do
			local line = string.format("  [Robots23]   %-15s %-7s", kind, tier(kind))
			for _, L in LEVELS do
				line ..= string.format(" L%d %5.2f>%5.2f", L, ttk(OLD, kind, L), ttk(Config, kind, L))
			end
			line ..= "  down"
			for _, L in LEVELS do
				local t = down(kind, L)
				line ..= if t then string.format(" %4.0f", t) else "    -"
			end
			print(line)
		end
	end
	if process.env.BALANCE_REPORT then
		test("Polish pass 23: the robot time-to-kill table (BALANCE_REPORT=1)", report)
	end

	-- #0 the band
	test("Polish pass 23 #0: every robot kind in its tier's band at 5, 15, 25 and 40", function()
		local n = 0
		for _, kind in kinds do
			local b = BANDS[tier(kind)]
			for _, L in LEVELS do
				local t = ttk(Config, kind, L)
				n += 1
				check(
					t >= b[L][1] and t <= b[L][2],
					string.format(
						"%s (%s) at %d: %.2f s (%.2f-%.2f)",
						kind,
						tier(kind),
						L,
						t,
						b[L][1],
						b[L][2]
					)
				)
				if L > Config.Enemies.scale.curve.from then
					local r = t / ttk(Config, kind, 15)
					check(
						r >= KEEP[1] and r <= KEEP[2],
						string.format(
							"%s at %d: %.2f of level 15's time (%.2f-%.2f)",
							kind,
							L,
							r,
							KEEP[1],
							KEEP[2]
						)
					)
				else
					check(ttk(Config, kind, L) == ttk(OLD, kind, L), kind .. " at " .. L .. ": as it was")
				end
			end
		end
		check(n >= 4 * 30, "every robot kind checked (" .. n .. ")")
		-- the old curve melted: a Burglar Bot at 40 took 0.36 of level 15's time
		check(ttk(OLD, "BurglarBot", 40) / ttk(OLD, "BurglarBot", 15) < 0.5, "before: robots melted at 40")
	end)

	test(
		"Polish pass 23 #0: a robot's hits take a typical hero down in about as long at every level",
		function()
			local n = 0
			for _, kind in kinds do
				local t5 = down(kind, 5)
				if t5 then
					for _, L in LEVELS do
						local r = (down(kind, L) :: number) / t5
						n += 1
						check(
							r >= DOWN[1] and r <= DOWN[2],
							string.format("%s at %d: downs a hero in %.2f of level 5's time", kind, L, r)
						)
					end
				end
			end
			check(n >= 4 * 25, "robots that hit checked (" .. n .. ")")
		end
	)

	test("Polish pass 23 #1: one curve, read in one place", function()
		local c = Config.Enemies.scale.curve
		local per = Config.Enemies.scale.hpPerLevel
		local prev = 0
		for L = 1, 50 do
			local k = Formulas.robotScale(Config, L)
			check(k > prev, "the curve rises at " .. L)
			prev = k
			check(
				BossMath.hpScale(Config, L) == Formulas.heroCurve(Config, L),
				"world bosses read the same curve"
			)
			if L <= c.from then
				check(math.abs(k - (1 + per * (L - 1))) < 1e-9, "level " .. L .. ": 6% a level as before")
			else
				local want = (1 + per * (c.from - 1))
					* (Formulas.heroCurve(Config, L) / Formulas.heroCurve(Config, c.from)) ^ c.follow
				check(
					math.abs(k - want) < 1e-9,
					"level " .. L .. ": the heroes' damage growth to the power follow"
				)
			end
		end
		check(c.from == 15 and c.follow == 0.9, "from 15, follow 0.9")
		check(
			-- (2026-12-25, nate's Duet Overhaul Doc 3H: "weak robots break in one or two hits in crowds") the rank and file's
			-- own share of their health comes first (Config.Brawl.fodder.hp); the curve over it is the same
			Formulas.enemyHealth(Config, "BurglarBot", 40)
				== math.floor(150 * Config.Brawl.fodder.hp.BurglarBot * Formulas.robotScale(Config, 40) + 0.5),
			"enemyHealth reads it"
		)
		check(Formulas.robotScale(OLD, 40) == 1 + per * 39, "no curve row: the straight line")
		check(
			has("src/shared/EnemySim.luau", "local hp = Formulas.enemyHealth(sim.config, kind, lvl)"),
			"every spawn reads it"
		)
		check(
			has("src/shared/BossCinema.luau", "def.hp * Formulas.robotScale(Config, level) * hpMult"),
			"the boss solo check too"
		)
		check(
			has("src/shared/BossMath.luau", "local at = Formulas.heroCurve(Config, level)"),
			"BossMath.hpScale reads it"
		)
		-- polish pass 22's incident multiplier is folded in: no service multiplies on top
		check(
			(IncidentPlan :: any).squadMult == nil and Config.Incidents.squads == nil,
			"squadMult folded in"
		)
		for _, f in
			{ "IncidentService", "EventService", "ContractService", "MissionService", "SideQuestService" }
		do
			check(not has(SV .. f .. ".luau", "squadMult"), f .. ": no second multiplier")
		end
		check(Config.Balance ~= nil, "the live ranges")
		local found = 0
		for _, k in Config.Balance.keys do
			if k.path == "Enemies.scale.curve.from" or k.path == "Enemies.scale.curve.follow" then
				found += 1
			end
		end
		check(found == 2, "nate can tune the curve live (Config.Balance)")
	end)

	test(
		"Polish pass 23 #2: heroes still feel stronger than robots below them; the gap rules hold",
		function()
			for _, L in { 5, 15, 30 } do
				for _, kind in { "BurglarBot", "BruteBot", "Captain", "Radiant" } do
					local r = ttk(Config, kind, L, L + 10) / ttk(Config, kind, L)
					check(
						r <= 0.7,
						string.format("a hero 10 levels above a level %d %s: %.2f of the time", L, kind, r)
					)
				end
			end
			-- Events.newHero: a hero far below an event's robots takes its hits as from a robot `gap` levels above it
			local gap = Config.Events.newHero
			local s = Config.Enemies.scale
			local hit = Formulas.gapDamage(Config, 100, 30, 10, gap)
			check(
				math.abs(
					hit
						- 100
							* (s.dmgBase + s.dmgPerLevel * (10 + gap.gap))
							/ (s.dmgBase + s.dmgPerLevel * 30)
				) < 1e-9,
				"Events.newHero's hit cap unchanged"
			)
			check(Formulas.gapDamage(Config, 100, 12, 10, gap) == 100, "inside the gap: the full hit")
			-- the world boss's 8-level gap and its fighter weights read the boss curve, which did not change
			check(Config.Boss.newHero ~= nil, "Boss.newHero kept")
			check(
				math.abs(BossMath.fighterWeight(Config, 25, 25) - 1) < 1e-9,
				"a hero at the boss's level counts 1"
			)
			check(
				BossMath.hpScale(Config, 20) == 1 and BossMath.hpScale(Config, 40) == 3.506,
				"the boss curve unchanged"
			)
		end
	)

	test("Polish pass 23 #3: the War-Frame and the story boss check on the same curve", function()
		-- BossCinema.soloSeconds (the story boss 40-100 s check) follows the robots' curve
		local r = BossCinema.soloSeconds(Config, "Radiant", 30, 1, false)
			/ BossCinema.soloSeconds(OLD, "Radiant", 30, 1, false)
		check(
			math.abs(r - Formulas.robotScale(Config, 30) / Formulas.robotScale(OLD, 30)) < 1e-9,
			"the boss solo check reads the curve"
		)
		local W = Config.Story.warframe
		for _, L in { 1, 8, 12, 15 } do
			check(
				math.abs(BossMath.warframeHp(Config, L) - BossMath.warframeHp(OLD, L)) <= 1,
				string.format("level %d: as before (%d)", L, BossMath.warframeHp(Config, L))
			)
		end
		check(W.atLevel == 15, "anchored at 15")
		for _, L in { 25, 40 } do
			local r = (BossMath.warframeHp(Config, L) / dps(L)) / (BossMath.warframeHp(Config, 15) / dps(15))
			check(r >= KEEP[1] and r <= KEEP[2], string.format("at %d: %.2f of level 15's time", L, r))
			local old = (BossMath.warframeHp(OLD, L) / dps(L)) / (BossMath.warframeHp(OLD, 15) / dps(15))
			check(old < 0.7, string.format("before at %d: %.2f (it melted)", L, old))
		end
	end)

	test("Polish pass 23 #4: Heroic robots and the nemesis ride the curve", function()
		-- Heroic incidents, events and contracts: robots levelBonus over the hero, a little tougher than a plain run
		local H = Config.Heroic
		for _, L in { 40, 45 } do
			local r = ttk(Config, "BurglarBot", HeroicRules.robotLevel(Config, L, true), L)
				/ ttk(Config, "BurglarBot", L)
			check(r >= 1.05 and r <= 1.4, string.format("Heroic at %d: x%.2f the time to beat", L, r))
		end
		local story = H.story
		local lv, hm = HeroicRules.storyFoes(Config, 40, true)
		check(lv == 40 + story.levelBonus and hm == story.hpMult, "Heroic story foes")
		-- the nemesis in the city: about as long to beat at 25 and 40 as at 15
		local N = Config.Nemesis
		local function nem(L: number): number
			return Formulas.enemyHealth(Config, N.body, L) * NemesisMath.hpMult(N, false, 1) / dps(L)
		end
		for _, L in { 25, 40 } do
			local r = nem(L) / nem(15)
			check(
				r >= KEEP[1] and r <= KEEP[2],
				string.format("the nemesis at %d: %.2f of level 15's time", L, r)
			)
		end
		-- a squad of 3's party scaling sits on top of the curve as before
		check(SidekickRules.partyHp(Config.Sidekick, 1) == 1, "solo party health x1")
	end)

	-- the side quest finales (Lane B's chains read the same robots; their config is not changed here): the time a
	-- typical hero alone takes to beat each finale villain at its chain's unlock level and at 40
	local function finales(): { any }
		local out = {}
		for _, chain in Config.SideQuests.chains do
			if not chain.dev then
				for _, step in chain.steps or {} do
					local seen = {}
					for _, g in { step.hero, step.villain, step } do
						if type(g) == "table" and g.kind == "finale" and not seen[g.enemy] then
							seen[g.enemy] = true
							for _, foe in { g, g.encore } do
								if type(foe) == "table" and foe.enemy then
									table.insert(out, {
										chain = chain.id,
										enemy = foe.enemy,
										hpMult = math.clamp(
											foe.hpMult or 1,
											Config.SideQuests.finale.hpMult[1],
											Config.SideQuests.finale.hpMult[2]
										),
										level = math.max(5, (chain.unlock and chain.unlock.level) or 5),
									})
								end
							end
						end
					end
				end
			end
		end
		return out
	end
	local function finaleTime(C: any, f: any, L: number): number
		local kind = SideQuestPlan.robotFor(Config, f.enemy)
		local e = Config.Enemies[kind]
		return Formulas.enemyHealth(C, kind, L) * f.hpMult / (dps(L) * (1 - (e.mitigation or 0)))
	end
	if process.env.BALANCE_REPORT then
		test("Polish pass 23: the side quest finale table (BALANCE_REPORT=1)", function()
			print(
				"  [Finales23] a typical hero alone, seconds before > after: at the chain's level, 25 and 40"
			)
			for _, f in finales() do
				print(
					string.format(
						"  [Finales23]   %-18s %-15s x%-4.1f L%-2d %5.1f>%5.1f  L25 %5.1f>%5.1f  L40 %5.1f>%5.1f",
						f.chain,
						f.enemy,
						f.hpMult,
						f.level,
						finaleTime(OLD, f, f.level),
						finaleTime(Config, f, f.level),
						finaleTime(OLD, f, 25),
						finaleTime(Config, f, 25),
						finaleTime(OLD, f, 40),
						finaleTime(Config, f, 40)
					)
				)
			end
		end)
	end
	test("Polish pass 23 #5: side quest finales keep their chain-level time at higher levels", function()
		local n = 0
		for _, f in finales() do
			n += 1
			-- (under the curve's start the heroes outgrow robots as before: the time is kept from 15, or the chain's
			-- own level past it)
			local base = math.max(f.level, Config.Enemies.scale.curve.from)
			local at = finaleTime(Config, f, base)
			for _, L in { 25, 40 } do
				if L > base then
					local r = finaleTime(Config, f, L) / at
					check(
						r >= 0.75 and r <= 1.05,
						string.format(
							"%s's %s at %d: %.2f of its level %d time",
							f.chain,
							f.enemy,
							L,
							r,
							f.level
						)
					)
				end
			end
		end
		check(n >= 20, "the finales checked (" .. n .. ")")
	end)

	-- (2026-11-26, Lane B: pass 23 found about 34 district finales falling in 1 to 7 s; each hpMult is now set for
	-- about 25 s, so a finale is a fight, never a one-hit pop)
	test("Polish pass 23 #5b: no side quest finale falls in under 15 s at its chain's level", function()
		local n = 0
		for _, f in finales() do
			n += 1
			local t = finaleTime(Config, f, f.level)
			check(
				t >= 15,
				string.format("%s's %s at level %d: %.1f s (x%g)", f.chain, f.enemy, f.level, t, f.hpMult)
			)
		end
		check(n >= 60, "the finales checked (" .. n .. ")")
	end)

	test(
		"Polish pass 23 #6: a new hero beside an event's robots beats them as robots a few levels up",
		function()
			local gap = Config.Events.newHero
			-- a level 5 hero by a level 30 event's Burglar Bot: as one 4 levels above it (was 2.8 s, 0.8 s at its level)
			local base = Formulas.enemyHealth(Config, "BurglarBot", 30) / dps(5)
			local k = Formulas.gapHit(Config, 1, 30, 5, gap)
			local t = base / k
			local want = Formulas.enemyHealth(Config, "BurglarBot", 5 + gap.gap) / dps(5)
			check(
				math.abs(t - want) < 0.02,
				string.format("level 5 by a level 30 robot: %.2f s (was %.2f)", t, base)
			)
			check(Formulas.gapHit(Config, 100, 12, 10, gap) == 100, "inside the gap: the hit as it is")
			check(Formulas.gapHit(Config, 100, 30, 10, nil) == 100, "no gap row: as it is")
			check(Formulas.gapHit(Config, 100, 20, 40, gap) == 100, "a hero above: as it is")
			check(
				has(SV .. "EnemyService.luau", "Formulas.gapHit(")
					and has(SV .. "EnemyService.luau", "if gapped and gapped.gapCap and attackerId then"),
				"the server applies it to capGap robots (event robots)"
			)
		end
	)
end
