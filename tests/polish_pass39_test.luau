-- The thirty-ninth polish pass (2026-11-27): gear and loot minute to minute, as a player lives it from level 1 to 50
-- (GearMath, LootTable, Inventory, GearService, Config.Gear and Config.Loot, the boss, incident, contract and event
-- drops). No new feature, no save change (ProfileSchema untouched).
-- #0 is a small pure sim of a hero's loot timeline: the spec's play model (Config.Economy.sim.per30: incidents,
-- contracts, world bosses; events at EVENTS a half hour, a model) at the level the pacing sim (EconomySim's full model)
-- puts the hero at that hour, the story missions' first clears as they open, every drop rolled on the live rules
-- (LootTable.roll, the boss tiers through BossMath.reward, the Legendary and Mythic rolls, GearMath.roll at
-- GearMath.dropLevel's item level); the hero wears whatever GearMath.better says beats its slot, salvages the rest and
-- puts its Dust into the cheapest next upgrade of what it wears. Read at 30 minutes, 3 hours and 10 hours (and a long
-- run for the first Legendary and Mythic), before (this pass's Config.Loot numbers put back) and after. Beside it, the
-- drops a minute of each activity on the real rules (tests/openworld_sim.luau's walk: the minutes an incident, a
-- contract and an event take), the retune price in minutes of income and the best gear's PvP edge.
-- The list is notes/Polish Pass.md ("Thirty-ninth pass"); the Studio checks are notes/Tasks.md 3400-3449. Called from
-- tests/run.luau:
--   require("./polish_pass39_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 39" runs just these (LOOT_REPORT=1 prints the tables).

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local Rng = require("../src/shared/Rng")
	local GearMath = require("../src/shared/GearMath")
	local LootTable = require("../src/shared/LootTable")
	local Inventory = require("../src/shared/Inventory")
	local ProfileSchema = require("../src/shared/ProfileSchema")
	local EconomySim = require("../src/shared/EconomySim")
	local BossMath = require("../src/shared/BossMath")
	local Progress = require("../src/shared/Progress")
	local PvpRules = require("../src/shared/PvpRules")
	local Formulas = require("../src/shared/Formulas")
	local report = process.env.LOOT_REPORT == "1"
	local G = Config.Gear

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

	-- the Config with this pass's loot numbers put back (contracts dropped every time; any tier could be a gadget)
	local function before(): any
		local c = table.clone(Config)
		c.Loot = table.clone(Config.Loot)
		c.Loot.sources = table.clone(Config.Loot.sources)
		local con = table.clone(Config.Loot.sources.contract)
		con.chance, con.rookie = nil, nil
		c.Loot.sources.contract = con
		c.Loot.gadgetTop = nil
		return c
	end

	---------------------------------------------------------------------------
	-- #0 the loot timeline
	---------------------------------------------------------------------------
	local EVENTS = 1.2 -- random events a typical hero joins a half hour (a model: one comes every 4 to 6 minutes)
	local HEROES = 120
	local pace = EconomySim.run(Config, 200, 70, 39, { full = true })
	local function levelAt(hours: number): number
		local L = 1
		for lv = 1, Config.Stats.levelCap do
			if pace.hoursTo[lv] <= hours then
				L = lv
			end
		end
		return L
	end

	type Hero = {
		worn: { [number]: any },
		pity: any,
		dust: number,
		dustIn: number,
		ups: number,
		drops: number,
		better: number,
		firsts: { [string]: number },
		missions: number,
		stashFull: number?,
		window: { drops: number, better: number },
	}

	local function grantPiece(
		cfg: any,
		rng: any,
		h: Hero,
		tier: string,
		boss: boolean,
		L: number,
		minute: number
	)
		local zone = GearMath.pieceZone(cfg, tier, boss, L, L)
		local ilvl = GearMath.itemLevel(cfg, rng, GearMath.dropLevel(cfg, zone, L))
		local opts: any = {
			gadget = rng:next() < cfg.Loot.gadgetChance and GearMath.gadgetOk(cfg, tier),
			path = "Volt",
		}
		if tier == "Mythic" then
			local list = {}
			for _, p in h.worn do
				table.insert(list, p)
			end
			opts = { slot = GearMath.mythicSlot(cfg, rng, list) }
		end
		local piece = GearMath.roll(cfg, rng, tier, ilvl, opts)
		piece.id = h.drops + 1
		h.drops += 1
		h.window.drops += 1
		if h.drops >= G.stashCap and not h.stashFull then
			h.stashFull = minute
		end
		if not h.firsts[tier] then
			h.firsts[tier] = minute
		end
		local worn = h.worn[piece.slot]
		if GearMath.better(cfg, piece, worn, L) then
			h.better += 1
			h.window.better += 1
			h.worn[piece.slot] = piece
			if worn then
				local d = GearMath.salvageValue(cfg, worn)
				h.dust += d
				h.dustIn += d
			end
		else
			local d = GearMath.salvageValue(cfg, piece)
			h.dust += d
			h.dustIn += d
		end
	end

	local function grant(cfg: any, rng: any, h: Hero, source: string, L: number, minute: number)
		local boss = cfg.Loot.sources[source].boss == true
		for _, tier in LootTable.roll(cfg, rng, source, { level = L, pity = h.pity }) do
			grantPiece(cfg, rng, h, tier, boss, L, minute)
		end
	end

	local function times(rng: any, rate: number): number
		local n = math.floor(rate)
		if rng:next() < rate - n then
			n += 1
		end
		return n
	end

	-- one hero's timeline; samples: { hours } -> a copy of the hero's numbers at each
	local function timeline(cfg: any, seed: number, hours: number, samples: { number }): { [number]: any }
		local rng = Rng.new(seed)
		local S = cfg.Economy.sim
		local h: Hero = {
			worn = {},
			pity = { epic = 0, legendary = 0, mythic = 0 },
			dust = 0,
			dustIn = 0,
			ups = 0,
			drops = 0,
			better = 0,
			firsts = {},
			missions = 1, -- the opening clears the Ceremony
			stashFull = nil,
			window = { drops = 0, better = 0 },
		}
		local out = {}
		local si = 1
		local lastSample = 0
		for b = 1, hours * 2 do
			local t0 = (b - 1) / 2
			local L = levelAt(t0)
			local function at(): number
				return (t0 + rng:next() * 0.5) * 60 -- the minute of play this drop came at
			end
			for _ = 1, times(rng, S.per30.incident) do
				grant(cfg, rng, h, "incident", L, at())
			end
			for _ = 1, times(rng, S.per30.contract) do
				grant(cfg, rng, h, "contract", L, at())
			end
			for _ = 1, times(rng, EVENTS) do
				grant(cfg, rng, h, "event", L, at())
			end
			for _ = 1, times(rng, S.per30.boss) do
				local r = rng:next()
				local tier = if r < S.bossTiers[1]
					then "participant"
					elseif r < S.bossTiers[1] + S.bossTiers[2] then "contributor"
					else "mvp"
				local m = at()
				for _, source in BossMath.reward(cfg, tier, true).drops do
					grant(cfg, rng, h, source, L, m)
				end
				if LootTable.mythic(cfg, rng, tier, { level = L, pity = h.pity }) then
					grantPiece(cfg, rng, h, "Mythic", true, L, m)
				end
				if tier ~= "mvp" and LootTable.legendary(cfg, rng, tier, { level = L, pity = h.pity }) then
					grantPiece(cfg, rng, h, "Legendary", true, L, m)
				end
			end
			local nextM = cfg.Story.missions[h.missions + 1]
			if nextM and L >= nextM.minLevel then
				h.missions += 1
				if nextM.loot then
					grant(cfg, rng, h, nextM.loot, math.max(L, nextM.minLevel), at())
				end
			end
			-- the Dust into the cheapest next upgrade of a worn stat piece, as long as it lasts
			while true do
				local best, cost = nil, math.huge
				for _, p in h.worn do
					local c = p.gadget == 0 and GearMath.upgradeCost(cfg, p)
					if c and c < cost then
						best, cost = p, c
					end
				end
				if not best or h.dust < cost then
					break
				end
				h.dust -= cost
				best.up += 1
				h.ups += 1
			end
			local tEnd = b / 2
			while samples[si] and tEnd >= samples[si] do
				local list = {}
				for _, p in h.worn do
					table.insert(list, p)
				end
				out[samples[si]] = {
					level = levelAt(samples[si]),
					drops = h.drops,
					better = h.better,
					perMin = h.window.drops / ((samples[si] - lastSample) * 60),
					betterShare = if h.window.drops > 0 then h.window.better / h.window.drops else 0,
					ups = h.ups,
					dust = h.dust,
					dustIn = h.dustIn,
					score = GearMath.totals(cfg, list).gearScore,
					firsts = table.clone(h.firsts),
					stashFull = h.stashFull,
				}
				h.window = { drops = 0, better = 0 }
				lastSample = samples[si]
				si += 1
			end
		end
		return out
	end

	local function median(list: { number }): number
		table.sort(list)
		if #list == 0 then
			return math.huge
		end
		return list[math.floor((#list + 1) / 2)]
	end

	-- the median of every hero's numbers at each sample
	local function measure(cfg: any, hours: number, samples: { number }): { [number]: any }
		local runs = {}
		for i = 1, HEROES do
			table.insert(runs, timeline(cfg, 3900 + i, hours, samples))
		end
		local out = {}
		for _, s in samples do
			local function med(key: string): number
				local l = {}
				for _, r in runs do
					table.insert(l, r[s][key] or math.huge)
				end
				return median(l)
			end
			local function first(tier: string): number
				local l = {}
				for _, r in runs do
					table.insert(l, r[s].firsts[tier] or math.huge)
				end
				return median(l)
			end
			out[s] = {
				level = runs[1][s].level,
				perMin = med("perMin"),
				betterShare = med("betterShare"),
				ups = med("ups"),
				dust = med("dust"),
				dustIn = med("dustIn"),
				score = med("score"),
				drops = med("drops"),
				stashFull = med("stashFull"),
				Rare = first("Rare"),
				Epic = first("Epic"),
				Legendary = first("Legendary"),
				Mythic = first("Mythic"),
			}
		end
		return out
	end

	local SAMPLES = { 0.5, 3, 10 }
	local after = measure(Config, 10, SAMPLES)
	local old = measure(before(), 10, SAMPLES)

	local function mins(m: number): string
		if m == math.huge then
			return "-"
		elseif m >= 120 then
			return string.format("%.1f h", m / 60)
		end
		return string.format("%d min", math.floor(m + 0.5))
	end

	test("Polish pass 39 #0: the loot timeline (30 minutes, 3 hours, 10 hours)", function()
		if report then
			print(
				"  at     lvl  drops/min (window)  better share  upgrades  Dust in / on hand  gear score  first Rare / Epic"
			)
			for _, s in SAMPLES do
				local b, a = old[s], after[s]
				print(
					string.format(
						"  %4.1fh  %3d  %.2f > %.2f         %2d%% > %2d%%      %3d > %3d  %5d > %5d / %4d > %4d  %4d > %4d  %s / %s",
						s,
						a.level,
						b.perMin,
						a.perMin,
						math.floor(b.betterShare * 100 + 0.5),
						math.floor(a.betterShare * 100 + 0.5),
						b.ups,
						a.ups,
						b.dustIn,
						a.dustIn,
						b.dust,
						a.dust,
						b.score,
						a.score,
						mins(a.Rare),
						mins(a.Epic)
					)
				)
			end
			print(
				string.format(
					"  the 150 stash full (never salvaging): %s > %s",
					mins(old[10].stashFull),
					mins(after[10].stashFull)
				)
			)
		end
		for _, s in SAMPLES do
			local a = after[s]
			check(
				a.perMin > 0.05 and a.perMin < 0.25,
				string.format("%.1f h: a drop every 4 to 20 minutes (%.2f)", s, a.perMin)
			)
			check(a.betterShare >= 0.10, string.format("%.1f h: at least 1 drop in 10 is worth wearing", s))
			check(a.score > 0, "it wears gear")
		end
		check(after[0.5].Rare <= 30, "the first Rare inside the first half hour: " .. mins(after[0.5].Rare))
		check(after[3].Epic <= 180, "the first Epic inside 3 hours (a story finale): " .. mins(after[3].Epic))
		check(after[10].ups > after[3].ups and after[3].ups > 0, "upgrades come all along")
		check(after[10].perMin <= old[10].perMin, "never more drops than before")
	end)

	test("Polish pass 39 #0b: the first Legendary and Mythic (the long run)", function()
		local long = measure(Config, 60, { 60 })[60]
		if report then
			print(
				string.format(
					"  first Legendary %s (level 30 at %.1f h), first Mythic %s (level 40 at %.1f h)",
					mins(long.Legendary),
					pace.hoursTo[30],
					mins(long.Mythic),
					pace.hoursTo[40]
				)
			)
		end
		check(long.Legendary >= pace.hoursTo[30] * 60, "no Legendary before level 30")
		check(long.Legendary <= (pace.hoursTo[30] + 16) * 60, "a Legendary within about 16 hours of level 30")
		check(long.Mythic >= pace.hoursTo[40] * 60, "no Mythic before level 40")
	end)

	---------------------------------------------------------------------------
	-- #3 drops a minute by activity, on the real rules (the open-world walk's minutes)
	---------------------------------------------------------------------------
	local OW = require("./openworld_sim")
	local function activityRates(cfg: any): { [number]: { [string]: number } }
		local out = {}
		for _, L in { 5, 20, 40 } do
			local r = OW.run(Config, { level = L, policy = "mixed", seed = 391, area = "downtown" })
			local row = {}
			for _, k in { "incident", "contract", "event" } do
				local p = r.pay[k]
				local minutes = p.time / math.max(1, p.count) / 60
				local s = cfg.Loot.sources[k]
				local pieces = LootTable.chance(s, L) * s.pieces
				row[k] = pieces / minutes
			end
			out[L] = row
		end
		return out
	end

	test("Polish pass 39 #3: no activity is the gear farm (drops a minute by activity)", function()
		local b, a = activityRates(before()), activityRates(Config)
		if report then
			print("  level  incident        contract        event")
			for _, L in { 5, 20, 40 } do
				print(
					string.format(
						"  %5d  %.2f > %.2f    %.2f > %.2f    %.2f > %.2f",
						L,
						b[L].incident,
						a[L].incident,
						b[L].contract,
						a[L].contract,
						b[L].event,
						a[L].event
					)
				)
			end
		end
		for _, L in { 5, 20, 40 } do
			check(b[L].contract > 1.9 * b[L].incident, "before: contracts were the gear farm at " .. L)
			check(
				a[L].contract <= 2 * math.max(a[L].incident, a[L].event),
				string.format(
					"level %d: a contract run at most twice an incident or event run (%.2f)",
					L,
					a[L].contract
				)
			)
		end
		local con = Config.Loot.sources.contract
		check(con.chance == 0.25 and con.rookie.below == 10 and con.rookie.chance == 0.5, "the contract row")
		local rows = LootTable.infoRows(Config)
		local found = false
		for _, row in rows do
			if row[1] == con.name then
				found = string.find(row[2], "25% chance", 1, true) ~= nil
					and string.find(row[2], "50% below level 10", 1, true) ~= nil
			end
		end
		check(found, "the Loot Info row says so")
	end)

	---------------------------------------------------------------------------
	-- #1 Magnet Palm, #2 Steady Beam: the two perks nothing read
	---------------------------------------------------------------------------
	test("Polish pass 39 #1: Magnet Palm doubles the rescue reach and quickens the hold", function()
		local reach, hold = GearMath.rescueReach(Config, { MagnetPalm = true }, 12, 0.4)
		check(reach == 24 and math.abs(hold - 0.32) < 1e-6, "24 studs, 0.32 s")
		local r2, h2 = GearMath.rescueReach(Config, { Rage = true }, 12, 0.4)
		check(r2 == 12 and h2 == 0.4, "without it, the base")
		check(
			has(SV .. "SiteKit.luau", "GearMath.rescueReach(Config, hero.perks, IC.rescueRange, 0)"),
			"the server's reach check"
		)
		check(
			has(SV .. "SiteKit.luau", 'CollectionService:AddTag(prompt, "RescuePrompt")'),
			"the prompts are tagged"
		)
		check(
			has(
				"src/client/Controllers/GadgetClient.luau",
				"GearMath.rescueReach(Config, State.hero.perks, reach, hold)"
			),
			"each device sets its own prompts"
		)
		-- (Lane C, 2026-11-27) the server checks a trigger against its own copy's distance, so the server's copy
		-- reaches as far as the perk does; a base 12 there would drop every 13 to 24 stud rescue
		check(
			has(
				SV .. "SiteKit.luau",
				"prompt.MaxActivationDistance = (GearMath.rescueReach(Config, { MagnetPalm = true }, IC.rescueRange, 0))"
			),
			"the server's prompt reaches as far as Magnet Palm"
		)
	end)

	test("Polish pass 39 #2: Steady Beam keeps a channel through a stun (half in PvP)", function()
		check(GearMath.steadyKeep(Config, { SteadyBeam = true }, false) == 1, "robots and bosses: kept whole")
		check(GearMath.steadyKeep(Config, { SteadyBeam = true }, true) == 0.5, "PvP: half of what is left")
		check(
			GearMath.steadyKeep(Config, {}, false) == 0 and GearMath.steadyKeep(Config, nil, true) == 0,
			"no perk: ends"
		)
		check(PvpRules.perk(Config, "SteadyBeam") == 0.5, "the perk table's half")
		local HS = SV .. "HeroService.luau"
		check(
			has(HS, "GearMath.steadyKeep(Config, hero.perks, pvp)") and has(HS, "steadyCut(hero, keep)"),
			"HeroService.cc"
		)
		local CS = SV .. "CombatService.luau"
		local _, n =
			string.gsub(src(CS), "HeroService.disabled%(hero%) and not HeroService.steady%(hero%)", "")
		check(n == 2, "the channel and held-beam steps both ask (" .. n .. ")")
		local _, p = string.gsub(src(CS), "nil, resist, true%)", "")
		check(
			p == 2 and has(CS, "eff.pvpSlow or eff.slow or 0.6, resist, true)"),
			"PvP's crowd control says it is PvP"
		)
	end)

	---------------------------------------------------------------------------
	-- #4 contract helpers' gear
	---------------------------------------------------------------------------
	test("Polish pass 39 #4: a contract's helpers get an incident clear's gear roll", function()
		local CS = src(SV .. "ContractService.luau")
		local a = string.find(CS, "ContractPlan.helperOk(Config, ledger, now, mate)", 1, true) -- (polish pass 42) the squad flag
		local b = string.find(CS, 'GearService.grant(\n\t\t\t\t\thp,\n\t\t\t\t\t"incident"', 1, true)
		check(a ~= nil and b ~= nil and b > a, "inside the helper ledger")
	end)

	---------------------------------------------------------------------------
	-- #5 #6 gadgets
	---------------------------------------------------------------------------
	test("Polish pass 39 #5 #6: Epic and better drops are never gadgets; a gadget is never BETTER", function()
		check(GearMath.gadgetOk(Config, "Common") and GearMath.gadgetOk(Config, "Rare"), "up to Rare")
		for _, t in { "Epic", "Legendary", "Mythic" } do
			check(not GearMath.gadgetOk(Config, t), t .. " never")
		end
		check(GearMath.gadgetOk(before(), "Legendary"), "before: any tier")
		local GS = SV .. "GearService.luau"
		check(
			has(GS, "GearMath.gadgetOk(Config, tier)") and has(GS, 'GearMath.gadgetOk(Config, "Legendary")'),
			"both rolls"
		)
		local rng = Rng.new(396)
		local hook = GearMath.roll(Config, rng, "Common", 20, { gadget = true })
		local other = GearMath.roll(Config, rng, "Rare", 20, { gadget = true })
		hook.id, other.id = 1, 2
		check(
			not GearMath.better(Config, other, hook, 20),
			"a Rare gadget is not BETTER than a worn Common one"
		)
		check(GearMath.better(Config, other, nil, 20), "into an empty slot it is")
		local a = GearMath.roll(Config, rng, "Rare", 20, { slot = "head" })
		local b = GearMath.roll(Config, rng, "Rare", 24, { slot = "head" })
		a.id, b.id = 3, 4
		check(GearMath.better(Config, b, a, 20), "stat pieces still compare their budget")
	end)

	---------------------------------------------------------------------------
	-- #7 a full stash keeps the piece worth more
	---------------------------------------------------------------------------
	test(
		"Polish pass 39 #7: a full stash keeps a same-tier piece of a higher level, and a gadget of a new kind",
		function()
			local p = ProfileSchema.default()
			local rng = Rng.new(397)
			for i = 1, G.stashCap do
				Inventory.add(Config, p, GearMath.roll(Config, rng, "Rare", if i <= 2 then 10 else 40))
			end
			local low = p.stash[1]
			local dust = p.currency.dust
			local kind, stored, got = Inventory.add(Config, p, GearMath.roll(Config, rng, "Rare", 45))
			check(
				kind == "replaced" and Inventory.find(p, stored.id) ~= nil,
				"a level 45 Rare takes a place (was Dust)"
			)
			check(
				Inventory.find(p, low.id) == nil and got > 0 and p.currency.dust == dust + got,
				"the level 10 Rare went"
			)
			local k2 = Inventory.add(Config, p, GearMath.roll(Config, rng, "Uncommon", 45))
			check(k2 == "replaced", "a level 45 Uncommon outranks the other level 10 Rare")
			local k3 = Inventory.add(Config, p, GearMath.roll(Config, rng, "Rare", 20))
			check(k3 == "salvaged", "a piece worth less than every one kept is Dust")
			-- gadgets: a new kind takes a place; the stash's last gadget of a kind is never the one taken
			local g1 = GearMath.roll(Config, rng, "Common", 40, { gadget = true })
			local kg, sg = Inventory.add(Config, p, g1)
			check(kg == "replaced", "a gadget of a kind the stash has none of takes a place")
			local g2 = GearMath.roll(Config, rng, "Common", 40, { gadget = true })
			local kg2 = Inventory.add(Config, p, g2)
			check(
				kg2 == (if g2.gadget == sg.gadget then "salvaged" else "replaced"),
				"a second of a kind is Dust, a new kind kept"
			)
			check(Inventory.find(p, sg.id) ~= nil, "the only gadget of its kind is kept")
			-- a Mythic takes an un-worked piece's place before an upgraded one
			local up = p.stash[3]
			for _, q in p.stash do
				if q.gadget == 0 and q.tier == 3 then
					up = q
					break
				end
			end
			up.up = 5
			local km = Inventory.add(Config, p, GearMath.roll(Config, rng, "Mythic", 50))
			check(
				km == "stashed" and Inventory.find(p, up.id) ~= nil,
				"the Mythic did not take the upgraded piece"
			)
		end
	)

	---------------------------------------------------------------------------
	-- the numbers checked and kept: retunes against income, the best gear's PvP edge
	---------------------------------------------------------------------------
	test(
		"Polish pass 39: retunes and upgrades against income; the best gear's PvP edge stays small",
		function()
			local S = Config.Economy.sim
			local lines = {}
			for _, L in { 10, 20, 40 } do
				local per30 = 0
				for k, n in { incident = S.per30.incident, contract = S.per30.contract } do
					local c = Progress.earn(Config, k == "contract" and "incident" or k, L, {})
					per30 += c * n
				end
				local retune = GearMath.retuneCost(Config, { tier = 3 } :: any)
				local minutes = retune / per30 * 30
				table.insert(
					lines,
					string.format(
						"level %d: a Rare retune %d Credits, %.0f min of income",
						L,
						retune,
						minutes
					)
				)
				-- a fixed price at every level (Config.Gear.retune, the spec's 800 x tier): NATE TO TUNE
				check(
					minutes <= (if L < 20 then 120 else 60),
					string.format("a retune is at most 1 to 2 hours' income at %d (%.0f min)", L, minutes)
				)
			end
			-- the PvP edge of a full Mythic +10 set over a fresh Rare set at the cap
			local rng = Rng.new(399)
			local function kit(tier: string, ilvl: number, up: number): any
				local worn = {}
				for slot = 1, 7 do
					local piece = GearMath.roll(Config, rng, tier, ilvl, { slot = G.slotOrder[slot] })
					piece.up = up
					table.insert(worn, piece)
				end
				return GearMath.totals(Config, worn).stats
			end
			local L = Config.Stats.levelCap
			local function fight(s: any): (number, number)
				local power = PvpRules.power(Config, L, s.Might)
				local health = PvpRules.health(Config, L, s.Vitality, "Powerhouse")
				local crit = Formulas.critChance(Config, s.Precision * Config.Pvp.minorScale)
				local cdr = Formulas.cooldownReduction(Config, s.Focus * Config.Pvp.minorScale)
				-- damage a second: Power, crits, and half of it from cooldown skills
				local dps = power * (1 + crit * Config.Stats.precision.critBonus) * (0.5 + 0.5 / (1 - cdr))
				return dps, health
			end
			local bd, bh = fight(kit("Mythic", 52, 10))
			local td, th = fight(kit("Rare", 50, 0))
			local edge = (bd / th) / (td / bh)
			table.insert(
				lines,
				string.format("PvP at %d: best gear (7 Mythic +10) over a fresh Rare set: %.2fx", L, edge)
			)
			if report then
				for _, l in lines do
					print("  " .. l)
				end
			end
			check(
				edge <= 1.35,
				string.format("the best gear's PvP edge stays under pass 24's level-gap band (%.2fx)", edge)
			)
		end
	)
end
