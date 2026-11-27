-- The seventh polish pass (2026-11-23; nate: "lacks so much polish"; retention: the first 30 minutes, then days 1 to 7):
-- progression and rewards in the missions lane's systems. Gear drops a hero can wear and that say when they are better,
-- a full stash that keeps the better piece, salvage that a misclick cannot cost you, a respec that leaves no slot empty,
-- saved builds that survive a trim, points and Credits never lost, loops that pay only who they say, a drone haul that
-- survives a server stop, the pacing sim as the game runs, and every field added today through a save from v19. The
-- list is notes/Polish Pass.md ("Seventh pass"). Called from tests/run.luau:
--   require("./polish_pass7_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 7" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local serde = require("@lune/serde")
	local Rng = require("../src/shared/Rng")
	local GearMath = require("../src/shared/GearMath")
	local Inventory = require("../src/shared/Inventory")
	local ProfileSchema = require("../src/shared/ProfileSchema")
	local AbilityRules = require("../src/shared/AbilityRules")
	local Progress = require("../src/shared/Progress")
	local EconomySim = require("../src/shared/EconomySim")
	local G, A = Config.Gear, Config.Abilities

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
	local function count(path: string, needle: string): number
		local n, at = 0, 1
		while true do
			local i = string.find(src(path), needle, at, true)
			if not i then
				return n
			end
			n += 1
			at = i + #needle
		end
	end
	local SV = "src/server/Services/"

	test(
		"Polish pass 7 #1: a drop's item level never tops what the hero can wear; a high hero keeps zone rewards",
		function()
			local rng = Rng.new(71)
			local worst = 0
			for _ = 1, 2000 do
				local ilvl = GearMath.itemLevel(Config, rng, GearMath.dropLevel(Config, 30, 8))
				worst = math.max(worst, ilvl)
				local piece = GearMath.roll(Config, rng, "Rare", ilvl)
				check(GearMath.canWear(Config, 8, piece), "a level 8 hero can wear every level 30 boss drop")
			end
			check(worst == 8 + G.equipSlack, string.format("the top drop is wearable at once (%d)", worst))
			check(
				GearMath.dropLevel(Config, 5, 50) == 5,
				"a level 50 at a level 5 incident gets level 5 gear"
			)
			check(GearMath.dropLevel(Config, 20, nil) == 20, "no hero: the zone's level")
			check(GearMath.dropLevel(Config, 1, 1) == 1, "level 1 stays level 1")
			check(
				-- (polish pass 30) grant, grantMythic and grantLegendary roll from GearMath.pieceZone's zone
				count(SV .. "GearService.luau", "GearMath.dropLevel(Config, zoneLevel,") == 1
					and count(SV .. "GearService.luau", "GearMath.dropLevel(Config, zone,") == 3,
				"grant, grantMythic, grantLegendary and grantPiece all roll from it"
			)
		end
	)

	test(
		"Polish pass 7 #2 #3: a better piece is marked better: the drop packet, the stash list and the card",
		function()
			local rng = Rng.new(72)
			local worn = GearMath.roll(Config, rng, "Uncommon", 20, { slot = "hands" })
			worn.id = 1
			local up = GearMath.roll(Config, rng, "Rare", 20, { slot = "hands" })
			up.id = 2
			local down = GearMath.roll(Config, rng, "Common", 10, { slot = "hands" })
			down.id = 3
			local far = GearMath.roll(Config, rng, "Epic", 40, { slot = "hands" })
			far.id = 4
			check(GearMath.better(Config, up, worn, 20), "a bigger budget is better")
			check(not GearMath.better(Config, down, worn, 20), "a smaller one is not")
			check(
				not GearMath.better(Config, far, nil, 20),
				"a piece the hero cannot wear yet is never better"
			)
			check(GearMath.better(Config, down, nil, 20), "anything wearable beats an empty slot")
			check(not GearMath.better(Config, worn, worn, 20), "the worn piece is not better than itself")
			local upgraded = table.clone(worn)
			upgraded.id = 5
			upgraded.up = 10
			check(GearMath.better(Config, upgraded, worn, 20), "upgrades count (the budget with upgrades)")
			local g1 = GearMath.roll(Config, rng, "Common", 20, { slot = "gadget" })
			local g2 = GearMath.roll(Config, rng, "Rare", 20, { slot = "gadget" })
			g1.id, g2.id = 6, 7
			-- (polish pass 39) a gadget's tier changes nothing: another gadget is never BETTER, only into an empty slot
			check(
				not GearMath.better(Config, g2, g1, 20)
					and not GearMath.better(Config, g1, g2, 20)
					and GearMath.better(Config, g2, nil, 20),
				"gadgets: never BETTER over a worn one"
			)
			check(has(SV .. "GearService.luau", "better = better or nil"), "LootDrop carries better")
			-- (polish pass 30) four: grantLegendary too
			check(count(SV .. "GearService.luau", "dropPacket(profile,") == 4, "every drop sends it")
			check(has("src/client/State.luau", "better = data.better"), "the device passes it to the toast")
			local gs = "src/client/Ui/GearScreen.luau"
			check(
				has(gs, '"  BETTER"') and has(gs, "GearMath.better(Config, piece, wornIn(piece.slot)"),
				"the stash list"
			)
			check(has(gs, "BETTER: +%d budget over your %s"), "the card names the gain over the worn piece")
		end
	)

	test("Polish pass 7 #4: a full stash keeps a better tier, never a worn or worked-on piece", function()
		local p = ProfileSchema.default()
		local rng = Rng.new(74)
		for _ = 1, G.stashCap do
			Inventory.add(Config, p, GearMath.roll(Config, rng, "Common", 10))
		end
		-- the weakest Commons: one worn, one upgraded; neither may go
		local a, b = p.stash[1], p.stash[2]
		a.ilvl, b.ilvl = 1, 1
		p.characters[1].equipment[a.slot] = a.id
		b.up = 1
		local dust = p.currency.dust
		local kind, stored, got = Inventory.add(Config, p, GearMath.roll(Config, rng, "Rare", 10))
		check(kind == "replaced" and Inventory.find(p, stored.id) ~= nil, "the Rare is kept")
		check(#p.stash == G.stashCap, "the stash stays at its cap")
		check(got > 0 and p.currency.dust == dust + got, "the weakest piece became Dust")
		check(
			Inventory.find(p, a.id) ~= nil and Inventory.find(p, b.id) ~= nil,
			"worn and upgraded pieces stay"
		)
		local k2 = Inventory.add(Config, p, GearMath.roll(Config, rng, "Common", 10))
		check(k2 == "salvaged", "the same tier as the weakest still becomes Dust")
	end)

	test(
		"Polish pass 7 #5 #6 #7: salvage cannot be lost to a misclick or refused by an alt's piece",
		function()
			local p = ProfileSchema.default()
			local rng = Rng.new(75)
			local ids = {}
			for _ = 1, 4 do
				local _, piece = Inventory.add(Config, p, GearMath.roll(Config, rng, "Common", 10))
				table.insert(ids, piece.id)
			end
			Inventory.find(p, ids[1]).up = 2
			local ok, why = Inventory.salvage(Config, p, ids)
			check(
				not ok and why == "invested" and #p.stash == 4,
				"a bulk salvage never takes an upgraded piece"
			)
			check((Inventory.salvage(Config, p, { ids[1] })), "one at a time it goes")
			local _, myth = Inventory.add(Config, p, GearMath.roll(Config, rng, "Mythic", 50))
			check(not (Inventory.salvage(Config, p, { ids[2], myth.id })), "nor a Mythic")
			-- an alt wears one: the device's list says so, and the bulk button leaves it out
			table.insert(p.characters, ProfileSchema.newCharacter())
			local alt = p.characters[2]
			local piece = Inventory.find(p, ids[2])
			alt.level = 30
			check((Inventory.equip(Config, p, alt, piece.id, piece.slot)), "the alt wears it")
			local view = ProfileSchema.clientView(p)
			check(
				view.wornElsewhere and table.find(view.wornElsewhere, piece.id) ~= nil,
				"the device is told"
			)
			check(#ProfileSchema.wornElsewhere(p, alt) == 0, "from the alt's side, nothing")
			local gs = "src/client/Ui/GearScreen.luau"
			check(
				has(gs, "and not wornElsewhere(p.id)\n\t\t\t\tand not GearMath.invested(Config, p)"),
				"bulk skips them"
			)
			check(
				has(gs, '"TAP AGAIN TO SALVAGE"') and has(gs, "askFirst(piece)"),
				"Rare or better asks twice"
			)
			check(has(gs, "elseif not elsewhere then"), "no EQUIP or SALVAGE on an alt's piece")
			check(has(gs, "NEEDS LV %d"), "a piece above the hero's level says so instead of EQUIP")
			check(
				has(gs, 'Instance.new("ScrollingFrame")\n\tcbScroll'),
				"the card's buttons scroll on a phone"
			)
		end
	)

	-- a level 30 Volt hero with four slotted skills at rank 3, a super at rank 2 and a mod
	local function builtHero()
		local set = "Volt"
		local ranks, loadout = AbilityRules.starter(Config, set)
		local pool = {}
		for _, id in A.order do
			local row = A.list[id]
			if row.set == set and row.slot == "skill" and not ranks[id] then
				table.insert(pool, id)
			end
		end
		local skills = table.clone(loadout.skills)
		for _, id in pool do
			if #skills >= AbilityRules.skillSlots(Config, 30) then
				break
			end
			local row = A.list[id]
			if AbilityRules.loadoutPoints(Config, skills) + row.pts <= A.loadoutCap then
				table.insert(skills, id)
			end
		end
		for _, id in skills do
			ranks[id] = 3
		end
		local super = AbilityRules.superOf(Config, set) :: string
		ranks[super] = 2
		local hero = { level = 30, startSet = set, ranks = ranks, bonusPoints = 0, credits = 0 }
		local l1 = { set = set, basic = AbilityRules.basicOf(Config, set), skills = skills, super = super }
		return hero, l1
	end

	test(
		"Polish pass 7 #8: a respec keeps every slotted skill and the super at rank 1; the rest comes back",
		function()
			local hero, l1 = builtHero()
			check((AbilityRules.validate(Config, hero, l1)), "the built loadout is valid")
			local ranks, outs = AbilityRules.respecKeep(Config, hero, { l1, table.clone(l1) })
			check(#outs == 2, "both loadouts")
			for _, id in l1.skills do
				check(ranks[id] == 1, id .. " kept at rank 1")
			end
			check(ranks[l1.super] == 1, "the super kept at rank 1")
			check(#outs[1].skills == #l1.skills and outs[1].super == l1.super, "no slot empty")
			local view = table.clone(hero)
			view.ranks = ranks
			check((AbilityRules.validate(Config, view, outs[1])), "the kept loadout is valid")
			local refund = AbilityRules.creditsSpent(Config, hero.ranks, "Volt")
				- AbilityRules.creditsSpent(Config, ranks, "Volt")
			check(refund > 0, string.format("ranks above 1 come back as Credits (%d)", refund))
			check(
				AbilityRules.pointsSpent(Config, ranks, "Volt")
					< AbilityRules.pointsSpent(Config, hero.ranks, "Volt"),
				"and as points"
			)
			local as = SV .. "AbilityService.luau"
			check(has(as, "AbilityRules.respecKeep(Config, hero"), "AbilityService.respec uses it")
			check(
				count(as, "DataService.saveSoon(hero.player)") >= 4,
				"rank, mod, respec and loadout save soon"
			)
		end
	)

	test(
		"Polish pass 7 #9 #10 #11 #12: a saved build survives a trim; its points and Credits come back",
		function()
			local hero, l1 = builtHero()
			local dropped = l1.skills[#l1.skills]
			hero.ranks[dropped] = nil -- trimmed on join
			check(not AbilityRules.validate(Config, hero, l1), "the old check refused the whole loadout")
			local fixed = AbilityRules.repairLoadout(Config, hero, l1) :: any
			check(
				fixed ~= nil and (AbilityRules.validate(Config, hero, fixed)),
				"the repaired loadout is valid"
			)
			check(
				#fixed.skills == #l1.skills - 1 and not table.find(fixed.skills, dropped),
				"only the bad pick goes"
			)
			check(fixed.super == l1.super, "the super stays")
			check(
				AbilityRules.repairLoadout(Config, hero, { set = "Blade", skills = {} }) == nil,
				"a wrong path is nil"
			)
			local low = table.clone(hero)
			low.level = 4
			local lowFix = AbilityRules.repairLoadout(Config, low, l1) :: any
			check(
				#lowFix.skills <= AbilityRules.skillSlots(Config, 4) and lowFix.super == nil,
				"slots and the super gate"
			)
			local hs = SV .. "HeroService.luau"
			check(
				has(hs, "AbilityRules.repairLoadout(Config, hero, loadout)"),
				"validLoadout repairs before it gives up"
			)
			check(
				has(hs, "table.sort(order, function(a, b)") and has(hs, "slotted[a] == true"),
				"a fixed trim order, slotted first"
			)
			check(
				has(
					hs,
					"open = cross < (Config.Abilities.crossMax or 0)\n\t\t\t\tif open then\n\t\t\t\t\tcross += 1"
				),
				"a dropped cross skill takes no place"
			)
			check(has(hs, "currency.banked += back"), "dropped ranks' Credits go to the bank")
		end
	)

	test(
		"Polish pass 7 #13 #22: the unlock lines name Mythic gear, cross-class skills and Heroic replays",
		function()
			local line = Progress.unlockAt(Config, G.tierLevel.Mythic) or ""
			check(string.find(line, "Mythic gear", 1, true) ~= nil, line)
			check(
				string.find(Progress.unlockAt(Config, G.tierLevel.Epic) or "", "Epic gear", 1, true) ~= nil,
				"Epic kept"
			)
			-- #22: the 20 to 30 dead zone (about 10 hours in the pacing sim) names level 25's cross-class skills; 40 Heroic
			local u25 = Progress.unlockAt(Config, A.crossLevel) or ""
			check(string.find(u25, "Powers from any class", 1, true) ~= nil, "level 25: " .. u25)
			check(string.find(line, "Heroic replays", 1, true) ~= nil, "level 40 names Heroic replays")
			local r = EconomySim.run(Config, 200, 40, 2026)
			local gap = r.hoursTo[A.crossLevel] - r.hoursTo[20]
			check(
				gap > 0 and gap < 6,
				string.format("20 to 25: %.1f h, no longer half of a 10 hour gap", gap)
			)
		end
	)

	test("Polish pass 7 #14: an incident's loops pay only the heroes its clear pays", function()
		check(
			has(SV .. "IncidentService.luau", "function IncidentService.paidPlayer(inc: any, heroId: number)"),
			"the rule"
		)
		for _, name in { "PassService", "DailyService", "RepService", "MentorService" } do
			check(has(SV .. name .. ".luau", "IncidentService.paidPlayer(inc, heroId)"), name)
		end
	end)

	test("Polish pass 7 #15: a drone haul survives a server stop and is never counted twice", function()
		local hq = SV .. "HqService.luau"
		local coll = string.find(src(hq), "local function collect(", 1, true) or 0
		local zero = string.find(src(hq), "from.hq.droneAt = 0", coll, true)
		check(zero ~= nil, "droneAt clears only when the haul is banked")
		check(
			has(hq, "haulChar[player] ~= ProfileSchema.active(profile)"),
			"another hero's haul is banked first"
		)
		check(
			has(hq, "return -- this hero's haul is already waiting for its tap"),
			"a second Loaded adds nothing"
		)
	end)

	test("Polish pass 7 #16: the pacing sim earns Renown as the game does (the rookie boost)", function()
		check(
			has("src/shared/EconomySim.luau", "r * Progress.rookie(Config, h.level)"),
			"run() boosts like addRenown"
		)
		local r = EconomySim.run(Config, 300, 10, 2026)
		check(r.p10 >= 20 and r.p90 <= 28, string.format("10 hours: levels %d to %d", r.p10, r.p90))
	end)

	test(
		"Polish pass 7 #20: every field added today survives a save from v19, a JSON round trip and a rejoin",
		function()
			local old = ProfileSchema.default()
			old.version = 19
			old.pity.mythic = nil
			old.trials = nil
			for _, c in old.characters do
				c.jobs = nil
				c.story.heroic = nil
			end
			old.mmo.travel[2] = nil
			local p = ProfileSchema.load(serde.decode("json", serde.encode("json", old)))
			check(p.version == ProfileSchema.VERSION, "migrated to the current version")
			check(p.pity.mythic == 0 and type(p.trials) == "table", "v21 and v22 fields")
			check(
				type(p.characters[1].jobs) == "table" and p.characters[1].story.heroic == 0,
				"v20 and v23 fields"
			)
			check(p.mmo.travel[2] == 0, "v19's second travel word")
			-- play a little, then save and load twice: nothing resets
			p.pity.mythic = 7
			p.pity.epic = 3
			p.characters[1].story.heroic = 5
			p.characters[1].hq.droneAt = 1234567
			p.currency.banked = 999
			p.stats.bountyWeek = 42
			p.daily.contractsDone = 3
			local _, piece = Inventory.add(Config, p, GearMath.roll(Config, Rng.new(1), "Epic", 25))
			piece.up, piece.retunes = 4, 1
			local back = ProfileSchema.load(serde.decode("json", serde.encode("json", p)))
			back = ProfileSchema.load(serde.decode("json", serde.encode("json", back)))
			check(back.pity.mythic == 7 and back.pity.epic == 3, "pity")
			check(back.characters[1].story.heroic == 5, "Heroic clears")
			check(back.characters[1].hq.droneAt == 1234567, "the drones' clock")
			check(back.currency.banked == 999 and back.stats.bountyWeek == 42, "the bank and the bounty week")
			check(back.daily.contractsDone == 3, "today's contracts")
			local again = Inventory.find(back, piece.id)
			check(
				again ~= nil and again.up == 4 and again.retunes == 1 and again.tier == piece.tier,
				"the piece"
			)
			check(
				serde.encode("json", back.characters[1].jobs) == serde.encode("json", p.characters[1].jobs),
				"the jobs"
			)
			check(serde.encode("json", back.trials) == serde.encode("json", p.trials), "the trials")
		end
	)
end
