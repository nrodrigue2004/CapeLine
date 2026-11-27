-- The forty-second polish pass (2026-11-27): playing as a squad (2 to 4 friends, mixed levels, a level 8 with a level
-- 35) across every system minute to minute. No new feature, no save change (ProfileSchema untouched).
-- #0 is a small pure sim of a mixed squad (SquadSim below) on the real rules:
--   (a) the low friend at the high one's incident or contract: the seconds one street robot (Burglar, Brute, Crane
--       Trooper and Sneak Bot, pass 27's 30 s EnemySim walk scaled on Formulas.enemyDamage's line) takes to down a
--       typical low hero (tests/balance_sim.luau Sim.typical's health), the seconds that hero takes to beat one (its
--       typical damage a second on Formulas.enemyHealth), beside an event (pass 9 and 23's gap rule), a story mission
--       (SidekickRules' raise: stats and gear at the mission level less 1, the owned ranks and slots) and its own level;
--       the high friend at the low one's incident; the Renown a clear pays the low friend (Progress.earn, the rookie
--       boost and pass 25's payLevel rule)
--   (b) Credits and Renown a hero a minute for a squad of 1 to 4 on incidents (every clear pays each squadmate,
--       IncidentService.share) and on contracts taken in turn (the owner's contract pay, the others the helper share
--       under its hourly cap), from tests/openworld_sim.luau's hour of play (its counts a model, not a rule)
--   (c) how far a moving incident's clear can be from its spawn (the tram, the convoy, the tow) against the squad
--       share's 250 studs
-- The list is notes/Polish Pass.md ("Forty-second pass"); the Studio checks are notes/Tasks.md 4050-4099. Called from
-- tests/run.luau:
--   require("./polish_pass42_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 42" runs just these (SQUAD_REPORT=1 prints the tables).

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local Formulas = require("../src/shared/Formulas")
	local EnemySim = require("../src/shared/EnemySim")
	local Progress = require("../src/shared/Progress")
	local ContractPlan = require("../src/shared/ContractPlan")
	local SquadRules = require("../src/shared/SquadRules")
	local SidekickRules = require("../src/shared/SidekickRules")
	local ZoneLevel = require("../src/shared/ZoneLevel")
	local HeroicRules = require("../src/shared/HeroicRules")
	local Sim = require("./balance_sim")
	local OW = require("./openworld_sim")
	local report = process.env.SQUAD_REPORT == "1"
	local E = Config.Enemies
	local S = E.scale
	local GAP = Config.Incidents.newHero
	local EVENT_GAP = Config.Events.newHero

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
	local function count(path: string, text: string): number
		local n, i = 0, 1
		while true do
			local a, b = string.find(src(path), text, i, true)
			if not a then
				return n
			end
			n += 1
			i = (b :: number) + 1
		end
	end
	local INC = "src/server/Services/IncidentService.luau"
	local CON = "src/server/Services/ContractService.luau"
	local ENS = "src/server/Services/EnemyService.luau"
	local ECO = "src/server/Services/EconomyService.luau"
	local SQS = "src/server/Services/SquadService.luau"

	---------------------------------------------------------------------------
	-- SquadSim (a): one street robot on a low friend
	---------------------------------------------------------------------------
	local STREET = { "BurglarBot", "BruteBot", "SparkDrone", "SneakBot" }
	local PAIRS = { { 5, 20 }, { 8, 35 }, { 15, 40 } }
	local dpsCache: { [string]: number } = {}
	-- pass 27's walk: a robot's damage a second on a hero at 30 studs (80 for a sniper) at level 20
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
	-- a robot's damage a second at `level` landing on a hero of heroLevel under a gap rule (nil: in full)
	local function robotDps(kind: string, level: number, heroLevel: number, gap: any?): number
		local d = dps20(kind) * (S.dmgBase + S.dmgPerLevel * level) / (S.dmgBase + S.dmgPerLevel * 20)
		return Formulas.gapDamage(Config, d, level, heroLevel, gap)
	end
	local function median(list: { number }): number
		return Sim.median(list)
	end
	-- seconds one robot of each kind takes to down a hero with hp (the median of the 4 kinds)
	local function downIn(hp: number, level: number, heroLevel: number, gap: any?): number
		local out = {}
		for _, kind in STREET do
			table.insert(out, hp / robotDps(kind, level, heroLevel, gap))
		end
		return median(out)
	end
	-- seconds a hero with dps takes to beat one (median of the 4 kinds), its hits under the gap rule
	local function beatIn(dps: number, level: number, heroLevel: number, gap: any?): number
		local out = {}
		for _, kind in STREET do
			local hit = Formulas.gapHit(Config, dps, level, heroLevel, gap)
			table.insert(out, Formulas.enemyHealth(Config, kind, level) / hit)
		end
		return median(out)
	end
	-- a sidekick in a story pocket: stats and gear at the raised level, its own slots, ranks and super lock
	local raisedCache: { [string]: { number } } = {}
	local function raised(low: number, mission: number): (number, number)
		local key = low .. ":" .. mission
		local c = raisedCache[key]
		if not c then
			local at = SidekickRules.raised(Config.Sidekick, low, mission)
			local dps, hp = {}, {}
			for _, set in Config.Abilities.sets do
				local hero = Sim.hero(Config, set, at)
				local own = Sim.hero(Config, set, low)
				hero.level = low
				hero.skillRank = own.skillRank
				hero.superRank = own.superRank
				table.insert(dps, (Sim.bestDamage(Config, hero, false)))
				table.insert(hp, hero.maxHealth)
			end
			c = { median(dps), median(hp) }
			raisedCache[key] = c
		end
		return c[1], c[2]
	end
	-- the zone floor of a hub incident (the friends meet in Downtown): 1
	local HUB = ZoneLevel.floor(Config, "hub")
	local function incRule(base: number): any
		return { gap = GAP.gap, floor = HUB, extra = 0, base = base }
	end
	local function renownClear(heroLevel: number, payLevel: number, old: boolean): number
		local _, r = Progress.earn(Config, "incident", payLevel)
		return r * Progress.rookie(Config, heroLevel, if old then nil else payLevel)
	end

	test(
		"Polish pass 42 #0a: a mixed squad's low friend at the high one's incident, an event, a mission",
		function()
			local lines = {}
			for _, pair in PAIRS do
				local lo, hi = pair[1], pair[2]
				local dLo, hpLo = Sim.typical(Config, lo)
				local dHi = Sim.typical(Config, hi)
				-- the high friend's incident: before (in full) > after (the gap rule at a hub site)
				local downBefore = downIn(hpLo, hi, lo, nil)
				local downAfter = downIn(hpLo, hi, lo, incRule(hi))
				local beatBefore = beatIn(dLo, hi, lo, nil)
				local beatAfter = beatIn(dLo, hi, lo, incRule(hi))
				local downOwn = downIn(hpLo, lo, lo, nil)
				local beatOwn = beatIn(dLo, lo, lo, nil)
				-- an event at the high friend's level (pass 9 and 23): the same rule
				local downEvent = downIn(hpLo, hi, lo, EVENT_GAP)
				-- a Heroic incident of the high friend: its 5 levels kept over the rule
				local hLevel = HeroicRules.robotLevel(Config, hi, true)
				local heroicRule = { gap = GAP.gap, floor = HUB, extra = hLevel - hi }
				local downHeroic = downIn(hpLo, hLevel, lo, heroicRule)
				-- the high friend's own Heroic: never softened for its owner
				local _, hpHi = Sim.typical(Config, hi)
				check(
					math.abs(downIn(hpHi, hLevel, hi, heroicRule) - downIn(hpHi, hLevel, hi, nil)) < 1e-6,
					"a Heroic incident is as hard as before for its own owner"
				)
				-- a story mission (a pair: partyHp 1.6) at the high friend's level, the low one raised
				local rd, rh = raised(lo, hi)
				local downMission = downIn(rh, hi, hi, nil)
				local beatMission = beatIn(rd, hi, hi, nil) * SidekickRules.partyHp(Config.Sidekick, 2)
				-- the high friend at the low one's incident
				local beatBored = beatIn(dHi, lo, hi, nil)
				local beatHiOwn = beatIn(dHi, hi, hi, nil)
				local rLow, rHigh = renownClear(lo, lo, false), renownClear(lo, hi, false)
				table.insert(
					lines,
					string.format(
						"| %d with %d | %.0f > %.0f s (own %.0f, event %.0f, Heroic %.0f) | %.1f > %.1f s (own %.1f) | %.0f s, %.1f s (x1.6) | %.2f s (own %.2f) | %.0f / %.0f |",
						lo,
						hi,
						downBefore,
						downAfter,
						downOwn,
						downEvent,
						downHeroic,
						beatBefore,
						beatAfter,
						beatOwn,
						downMission,
						beatMission,
						beatBored,
						beatHiOwn,
						rHigh,
						rLow
					)
				)
				-- the finding: in full a robot downs the low friend in under half its own level's time
				check(
					downBefore < downOwn * 0.5,
					string.format("%d+%d: the finding holds (in full %.0f s)", lo, hi, downBefore)
				)
				-- after: within the event's and close to its own level's (4 levels up)
				check(
					downAfter >= downOwn * 0.7 and math.abs(downAfter - downEvent) < 1e-6,
					string.format(
						"%d+%d: a robot downs the low friend in %.0f s (own %.0f)",
						lo,
						hi,
						downAfter,
						downOwn
					)
				)
				check(
					beatAfter <= beatOwn * 1.6,
					string.format("%d+%d: beats one in %.1f s", lo, hi, beatAfter)
				)
				check(beatBefore >= beatAfter * 1.5, "the gap was 1.5x or more slower to beat")
				-- the Heroic's own levels kept: harder than a plain one for the low friend too
				check(downHeroic < downAfter, "a Heroic incident is still harder")
			end
			-- the rookie boost: a level 3 at a level 35 squadmate's clear
			local before3 = renownClear(3, 35, true)
			local after3 = renownClear(3, 35, false)
			local own3 = renownClear(3, 3, false)
			check(before3 > own3 * 2.5, "the finding: the rookie boost on a high squadmate's pay")
			check(after3 <= own3 * 1.1 and after3 >= own3 * 0.8, "after: about a level 3's own boosted clear")
			check(
				math.abs(renownClear(3, 6, false) - renownClear(3, 6, true)) < 1e-6,
				"within the gap: the boost stays"
			)
			if report then
				print("\nThe low friend (seconds; before > after):")
				print(
					"| Pair | A robot downs the low friend at the high one's incident | The low friend beats one | Story mission (raised): downed, beats one | The high friend beats one of the low one's | Renown a clear: the high one's / its own |"
				)
				for _, l in lines do
					print(l)
				end
				print(
					string.format(
						"Rookie boost: a level 3 at a level 35 squadmate's clear %.0f > %.0f Renown (its own clear %.0f)",
						before3,
						after3,
						own3
					)
				)
			end
		end
	)

	---------------------------------------------------------------------------
	-- SquadSim (b): pay a hero a minute for a squad of 1 to 4
	---------------------------------------------------------------------------
	test(
		"Polish pass 42 #0b: a squad's pay a hero a minute, incidents and contracts taken in turn",
		function()
			OW.squadShare = true
			local CC = Config.Contracts
			local lines = {}
			for _, level in { 8, 20, 40 } do
				local soloContract = 0
				for n = 1, 4 do
					local incidents, contracts, conR, conC = 0, 0, 0, 0
					local seeds = 2
					for seed = 1, seeds do
						local ri = OW.run(
							Config,
							{ level = level, n = math.min(n, 3), policy = "incidents", seed = seed }
						)
						incidents += ri.incidents * 2 -- 30 minutes: an hour
						local rc = OW.run(
							Config,
							{ level = level, n = math.min(n, 3), policy = "contracts", seed = seed }
						)
						for _, s in rc.seq do
							if s.kind == "contract" then
								contracts += 2
								local c, r = ContractPlan.pay(Config, s.what, level, 99, false)
								conC += c * 2
								conR += r * 2
							end
						end
					end
					incidents /= seeds
					contracts /= seeds
					conC /= seeds
					conR /= seeds
					-- a squad of 4 moves at the model's squad-of-3 pace (its crowd adds robots as it grows)
					local ic, ir = Progress.earn(Config, "incident", level)
					local incR, incC = incidents * ir / 60, incidents * ic / 60
					-- contracts in turn: each owns 1/n of them, helps the rest under the cap
					local helps = contracts * (n - 1) / n
					local function perHero(cap: number): (number, number)
						local paid = math.min(helps, cap)
						return (conC / n + paid * ic) / 60, (conR / n + paid * ir) / 60
					end
					local bc, br = perHero(CC.helper.perHour)
					local ac, ar = perHero(CC.helper.squadPerHour)
					local uc, ur = perHero(math.huge)
					if n == 1 then
						soloContract = ar
					end
					table.insert(
						lines,
						string.format(
							"| %d, %d | %d / %d | %.0f Cr, %.0f R | %.0f > %.0f Cr, %.0f > %.0f R (no cap %.0f R) |",
							level,
							n,
							math.floor(incidents + 0.5),
							math.floor(contracts + 0.5),
							incC,
							incR,
							bc,
							ac,
							br,
							ar,
							ur
						)
					)
					if n > 1 then
						check(helps > CC.helper.perHour * 2, "the finding: a squad helps well past 6 an hour")
						check(
							ar > br * 1.15,
							string.format(
								"level %d squad of %d: contract pay up %.0f > %.0f",
								level,
								n,
								br,
								ar
							)
						)
						-- never a farm: under taking one's own contracts alone, even uncapped
						check(
							ur < soloContract,
							string.format("level %d, %d: under solo contracts", level, n)
						)
						-- the model's play is about twice a real one's (pass 8): a real squad helps about half these
						check(helps / 2 <= CC.helper.squadPerHour, "the squad cap sits above an honest pace")
					end
				end
			end
			if report then
				print(
					"\nA squad's pay a hero a minute (incidents / contracts an hour, the model's pace; before > after):"
				)
				print("| Level, squad | Incidents / contracts an hour | Incidents | Contracts in turn |")
				for _, l in lines do
					print(l)
				end
			end
		end
	)

	---------------------------------------------------------------------------
	-- SquadSim (c): a moving incident's clear against the share's 250 studs
	---------------------------------------------------------------------------
	test(
		"Polish pass 42 #0c: a moving incident ends far from its spawn: the share reaches the clear",
		function()
			local IC = Config.Incidents
			local far = {}
			for tid, t in IC.templates do
				for _, step in t.steps or {} do
					local run = 0
					if step.moving then
						run = step.moving * (t.time or 60) * 0.95
					elseif step.kind == "convoy" then
						run = (step.legs or 6) * IC.convoyLeg
					elseif step.kind == "tug" then
						run = step.dist or 0
					end
					if run > 0 then
						far[tid] = math.max(far[tid] or 0, run)
					end
				end
			end
			local past = 0
			local names = {}
			for tid, run in far do
				-- a squadmate fighting 30 studs past the end of it
				if run + 30 > Config.Squad.shareRange then
					past += 1
					table.insert(names, string.format("%s %.0f", tid, run))
				end
			end
			table.sort(names)
			check(past >= 2, "the finding: some moving goals end past the share's reach from the spawn")
			check(has(INC, "inc.goalAt = goalPos(inc, step)"), "the goal's spot is kept each tick")
			check(
				has(INC, "IncidentService.share(inc.helpers, at)"),
				"the share also from where it was cleared"
			)
			if report then
				print(
					"\nMoving incidents whose end can lie past 250 studs from the spawn: "
						.. table.concat(names, ", ")
				)
			end
		end
	)

	---------------------------------------------------------------------------
	-- #1 the gap rule on incident and contract robots
	---------------------------------------------------------------------------
	test(
		"Polish pass 42 #1: incident and contract robots meet a low squadmate as 4 levels up, never under the floor",
		function()
			-- pass 9's rule unchanged without a floor or extra
			check(Formulas.gapLevel(20, 3, EVENT_GAP) == 7, "pass 9: hero + gap")
			check(Formulas.gapLevel(7, 3, EVENT_GAP) == nil, "within the gap: as it is")
			check(Formulas.gapDamage(Config, 40, 12, 12 - EVENT_GAP.gap, EVENT_GAP) == 40, "pass 9's check")
			-- the floor: a level 8 at a coast incident (floor 20) meets it at 20
			local coast = ZoneLevel.floor(Config, "coast")
			check(coast >= 15, "the coast has a high floor")
			check(
				Formulas.gapLevel(coast, 8, { gap = 4, floor = coast }) == nil,
				"own incident under a floor: in full"
			)
			check(
				Formulas.gapLevel(35, 8, { gap = 4, floor = coast }) == coast,
				"a squadmate's above the floor: at the floor"
			)
			check(Formulas.gapLevel(35, 8, { gap = 4, floor = 1 }) == 12, "in the hub: 4 over the hero")
			-- extra: a Heroic robot (5 over its incident) keeps its 5
			check(
				Formulas.gapLevel(40, 35, { gap = 4, floor = 1, extra = 5 }) == nil,
				"a Heroic owner: in full"
			)
			check(
				Formulas.gapLevel(40, 8, { gap = 4, floor = 1, extra = 5 }) == 17,
				"a low friend at a Heroic: 4 + 5 over"
			)
			local d = Formulas.enemyDamage(Config, "BruteBot", 35)
			local g = Formulas.gapDamage(Config, d, 35, 8, { gap = 4, floor = 1 })
			check(
				math.abs(g - Formulas.enemyDamage(Config, "BruteBot", 12)) < 1e-6,
				"its hit as a level 12's"
			)
			local h = Formulas.gapHit(Config, 100, 35, 8, { gap = 4, floor = 1 })
			check(
				math.abs(h - 100 * Formulas.robotScale(Config, 35) / Formulas.robotScale(Config, 12)) < 1e-6,
				"and hits on it as on a level 12"
			)
			check(GAP.gap == EVENT_GAP.gap, "the same 4 as an event's")
			-- wiring: every incident robot (squads, the fake, the convoy, the runner) and every contract robot
			check(count(INC, "gapTag(inc, id)") == 4, "IncidentService tags its 4 spawn sites")
			check(has(INC, "ZoneLevel.floorAt(Config, inc.pos.X, inc.pos.Z"), "the site's floor")
			check(
				has(CON, "EnemyService.capGap(id, { gap = Config.Incidents.newHero.gap, floor = floor"),
				"contracts too"
			)
			check(has(ENS, "gapped.gapRule or Config.Events.newHero"), "the hit on the robot reads its rule")
			check(has(ENS, "by.gapRule or Config.Events.newHero"), "the robot's hit reads its rule")
			check(
				has(ENS, "extra = if rule.base then math.max(0, e.level - rule.base)"),
				"Heroic and elite levels kept"
			)
		end
	)

	---------------------------------------------------------------------------
	-- #2 the rookie boost at a high squadmate's pay
	---------------------------------------------------------------------------
	test(
		"Polish pass 42 #2: incident, contract and rescue pay at their level: no rookie boost far above the hero",
		function()
			local R = Config.Economy.rookie
			check(Progress.rookie(Config, 3, 35) == 1, "a level 3 paid at 35: no boost")
			check(Progress.rookie(Config, 3, 3 + R.gap) == R.renown[3], "within the gap: boosted")
			check(
				has(INC, "EconomyService.addRenown(player, renown, false, inc.plan.level)"),
				"an incident clear"
			)
			check(
				has(ECO, "EconomyService.addRenown(player, renown, false, zoneLevel)"),
				"every reward() (rescues)"
			)
			check(
				count(CON, "EconomyService.addRenown(") == count(CON, ", false, r.saved.level)"),
				"contract pay and helpers"
			)
		end
	)

	---------------------------------------------------------------------------
	-- #3 the contract helper cap and squads
	---------------------------------------------------------------------------
	test("Polish pass 42 #3: a squadmate's contract shares have their own hourly cap", function()
		local H = Config.Contracts.helper
		check(H.squadPerHour > H.perHour, "a squad's cap above a stranger's")
		local strangers, squad = {}, {}
		local paidS, paidQ = 0, 0
		for i = 1, 60 do
			local now = i * 60 -- a contract a minute for an hour
			if ContractPlan.helperOk(Config, strangers, now) then
				table.insert(strangers, now)
				paidS += 1
			end
			if ContractPlan.helperOk(Config, squad, now, true) then
				table.insert(squad, now)
				paidQ += 1
			end
		end
		check(paidS == H.perHour, "a stranger: 6 an hour as before")
		check(paidQ == H.squadPerHour, "a squadmate: its own cap")
		check(has(CON, "local book = if mate then squadPaid else helperPaid"), "two ledgers")
		check(has(CON, "FlagService.allyCheck(owner, hero)"), "squadmates by the ally rule")
	end)

	---------------------------------------------------------------------------
	-- #4 the share from where the incident was cleared
	---------------------------------------------------------------------------
	test("Polish pass 42 #4: the squad share counts mates beside the clear, not only by the spawn", function()
		check(has(INC, "goalAt: Vector3?"), "the Live row keeps it")
		check(has(INC, "if at and (at - inc.pos).Magnitude > 1 then"), "a second share only when it moved")
		check(Config.Squad.shareRange == 250, "the share's reach")
	end)

	---------------------------------------------------------------------------
	-- #5 kicked or leaving mid-fight: a short ally grace
	---------------------------------------------------------------------------
	test("Polish pass 42 #5: ex-squadmates stay allies for splitGrace s after a kick or a leave", function()
		local G = Config.Squad.splitGrace
		check(G > 0 and G <= 10, "a short grace")
		local st = SquadRules.new()
		SquadRules.invite(Config, st, 1, 2, 0)
		SquadRules.accept(Config, st, 2, 1)
		SquadRules.invite(Config, st, 1, 3, 1)
		SquadRules.accept(Config, st, 3, 2)
		check(SquadRules.allies(st, 1, 3), "squadmates")
		check(SquadRules.kick(st, 1, 3, 100), "kicked at 100 s")
		check(not SquadRules.allies(st, 1, 3), "no longer squadmates")
		check(SquadRules.splitAllies(Config, st, 1, 3, 100 + G - 0.1), "still allies just under the grace")
		check(SquadRules.splitAllies(Config, st, 3, 2, 101), "with every ex-mate, either order")
		check(not SquadRules.splitAllies(Config, st, 1, 3, 100 + G), "then not")
		check(not SquadRules.splitAllies(Config, st, 1, 4, 100), "never with a stranger")
		-- the squad goes when its second-last member leaves: that pair too
		SquadRules.leave(st, 2, 200)
		check(SquadRules.squadOf(st, 1) == nil, "a squad of one is gone")
		check(SquadRules.splitAllies(Config, st, 1, 2, 201), "the last pair too")
		-- old rows are pruned on the next leave
		SquadRules.invite(Config, st, 5, 6, 300)
		SquadRules.accept(Config, st, 6, 300)
		SquadRules.leave(st, 6, 400)
		check((st.split :: any)["1:3"] == nil, "old splits pruned")
		-- a leave without a time (a test, the Dev panel) keeps no grace
		local st2 = SquadRules.new()
		SquadRules.invite(Config, st2, 1, 2, 0)
		SquadRules.accept(Config, st2, 2, 0)
		SquadRules.leave(st2, 2)
		check(not SquadRules.splitAllies(Config, st2, 1, 2, 0), "no time: no grace")
		check(has(SQS, "SquadRules.splitAllies(Config, st, ua, ub, os.clock())"), "the ally check reads it")
		check(has(SQS, "SquadRules.leave(st, player.UserId, os.clock())"), "a leave notes the time")
		check(has(SQS, "SquadRules.kick(st, player.UserId, userId, os.clock())"), "a kick too")
	end)
end
