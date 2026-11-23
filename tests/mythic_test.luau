-- Mythic gear (Phase 2, Everything Left 495, 2026-11-23): red pieces with a main stat, 3 bonuses, a perk and a red
-- aura everyone sees, dropped only by defeated world bosses at level 40+. Checked here:
--   * the tier row (red, 3 bonuses, a perk, boss only) and the level gate at 40
--   * LootTable.mythic: the rate by contribution tier over 40,000 rolls, the pity, the level gate, floor and retreats
--   * no loot table, shop, Robux product, pass, promo code or salvage path makes a Mythic
--   * the pieces: always a stat slot, main stat + 3 different bonuses + a Legendary-list perk, budget kept
--   * a full stash keeps a new Mythic; the save's Mythic pity (v21)
--   * the aura's per-preset cap (GearMath.auraPick) and its wiring
-- Called from tests/run.luau: require("./mythic_test")({ test = test, check = check, Config = Config })
-- ONLY="Mythic" runs just these.

local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local Rng = require("../src/shared/Rng")
	local LootTable = require("../src/shared/LootTable")
	local GearMath = require("../src/shared/GearMath")
	local Inventory = require("../src/shared/Inventory")
	local ProfileSchema = require("../src/shared/ProfileSchema")
	local ShopRules = require("../src/shared/ShopRules")
	local G, L = Config.Gear, Config.Loot
	local M = L.mythic

	local function src(path: string): string
		return fs.readFile(path)
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end
	local function fixed(v: number)
		return {
			next = function()
				return v
			end,
			int = function(_, lo, _)
				return lo
			end,
		}
	end

	test("Mythic: the tier is red, a main stat + 3 bonuses + a perk, boss only, from level 40", function()
		local row = G.tiers.Mythic
		check(G.tierOrder[6] == "Mythic", "the sixth tier in save order")
		check(row.color[1] >= 200 and row.color[2] < 100 and row.color[3] < 100, "red")
		check(row.bonus == 3 and row.perk == true and row.bossOnly == true, "3 bonuses, a perk, boss only")
		check(row.mult > G.tiers.Legendary.mult, "a bigger budget than Legendary")
		check(G.tierLevel.Mythic == 40 and M.level == 40, "level gate 40 (cap 50)")
		check(Config.Stats.levelCap >= M.level, "reachable under the level cap")
		check(LootTable.gate(Config, "Mythic", 39) == "Legendary", "gated below 40")
		check(LootTable.gate(Config, "Mythic", 40) == "Mythic", "allowed at 40")
		local only = 0
		for _, name in G.tierOrder do
			if G.tiers[name].bossOnly then
				only += 1
			end
		end
		check(only == 1, "Mythic is the one boss-only tier")
	end)

	test("Mythic: drop rates by boss tier over 40,000 rolls, none for floor, retreat or level 39", function()
		check(
			M.chance.participant < M.chance.contributor and M.chance.contributor < M.chance.mvp,
			"scaled by tier"
		)
		check(M.chance.mvp <= 0.05, "a small chance")
		for tier, chance in M.chance do
			local rng = Rng.new(495 + math.floor(chance * 1000))
			local n, hits = 40000, 0
			for _ = 1, n do
				if LootTable.mythic(Config, rng, tier, { level = 45, pity = {}, noPity = true }) then
					hits += 1
				end
			end
			local rate = hits / n
			check(math.abs(rate - chance) < 0.004, string.format("%s %.4f near %.3f", tier, rate, chance))
		end
		local pity = { mythic = 7 }
		for _ = 1, 500 do
			check(
				not LootTable.mythic(Config, fixed(0), "mvp", { level = 39, pity = pity }),
				"level 39: never, even on a perfect roll"
			)
			check(
				not LootTable.mythic(Config, fixed(0), "floor", { level = 50, pity = pity }),
				"floor: never"
			)
			check(not LootTable.mythic(Config, fixed(0), "", { level = 50, pity = pity }), "no tier: never")
		end
		check(pity.mythic == 7, "rolls that do not happen leave the pity alone")
		check(
			has("src/server/Services/BossService.luau", "defeated and GearService.grantMythic("),
			"a retreat rolls none"
		)
	end)

	test("Mythic: pity: the 40th rolled boss in a row with no Mythic gives one, then resets", function()
		check(M.pity >= 20 and M.pity <= 80, "pity " .. M.pity)
		local pity = { epic = 0, legendary = 0, mythic = 0 }
		local never = fixed(0.999)
		for i = 1, M.pity - 1 do
			check(
				not LootTable.mythic(Config, never, "participant", { level = 50, pity = pity }),
				"miss " .. i
			)
		end
		check(pity.mythic == M.pity - 1, "misses counted")
		check(
			LootTable.mythic(Config, never, "participant", { level = 50, pity = pity }),
			"the pity one hits"
		)
		check(pity.mythic == 0, "and resets")
		check(
			LootTable.mythic(Config, fixed(0), "contributor", { level = 50, pity = pity }),
			"a lucky roll hits"
		)
		check(pity.mythic == 0, "a hit resets")
		local none = { mythic = M.pity - 1 }
		check(
			not LootTable.mythic(Config, never, "mvp", { level = 50, pity = none, noPity = true }),
			"noPity (odds tests) skips it"
		)
		local info = LootTable.infoRows(Config)
		check(
			string.find(info[#info - 1][2], "Mythic", 1, true) ~= nil,
			"Loot Info shows the Mythic odds and pity"
		)
		check(string.find(info[#info][2], "Mythic from level 40", 1, true) ~= nil, "and its level gate")
	end)

	test("Mythic: no loot table, shop, Robux product, pass, promo or salvage makes a Mythic", function()
		for key, row in L.sources do
			check(row.odds == nil or row.odds.Mythic == nil, key .. " has no Mythic odds")
			check(row.fixed == nil or table.find(row.fixed, "Mythic") == nil, key .. " fixes no Mythic")
			local rng = Rng.new(#key * 31)
			local pity = { epic = 0, legendary = 0, mythic = 0 }
			for _ = 1, 3000 do
				for _, tier in LootTable.roll(Config, rng, key, { level = 50, pity = pity }) do
					check(tier ~= "Mythic", key .. " never rolls a Mythic")
				end
			end
		end
		-- the shop, passes and promo codes never name the tier
		for _, path in { "src/config/Shop.luau", "src/config/Pass.luau", "src/config/Promo.luau" } do
			check(not has(path, "Mythic"), path .. " never names Mythic")
		end
		for _, path in { "src/shared/ShopRules.luau", "src/server/Services/PurchaseService.luau" } do
			check(not has(path, "Mythic") and not has(path, "GearMath.roll"), path .. " makes no gear")
		end
		-- every Robux product: the stash stays as it was
		local profile = ProfileSchema.default()
		for key in Config.Shop.products do
			ShopRules.grant(Config, profile, key, "myth-" .. key)
		end
		check(#profile.stash == 0, "no product adds a piece")
		-- salvage only gives Dust (no up-convert): 20 Legendaries become Dust and no piece
		local p2 = ProfileSchema.default()
		local rng = Rng.new(7)
		local ids = {}
		for _ = 1, 20 do
			local _, piece = Inventory.add(Config, p2, GearMath.roll(Config, rng, "Legendary", 50))
			table.insert(ids, piece.id)
		end
		local ok = Inventory.salvage(Config, p2, ids)
		check(ok and #p2.stash == 0 and p2.currency.dust > 0, "salvage gives Dust, never a piece")
		-- the server's only Mythic maker is GearService.grantMythic, and only BossService calls it
		check(
			has("src/server/Services/GearService.luau", 'GearMath.roll(Config, rng, "Mythic"'),
			"grantMythic rolls it"
		)
		check(
			has("src/server/Services/GearService.luau", "G.tiers[tier].bossOnly then"),
			"grantPiece refuses it"
		)
		for _, name in fs.readDir("src/server/Services") do
			local text = src("src/server/Services/" .. name)
			if name ~= "GearService.luau" and name ~= "BossService.luau" then
				check(not string.find(text, "grantMythic", 1, true), name .. " never grants a Mythic")
				check(not string.find(text, '"Mythic"', 1, true), name .. " never names the tier")
			end
		end
	end)

	test("Mythic: every piece is a stat piece with its main stat, 3 bonuses and a perk", function()
		local rng = Rng.new(2026)
		for i = 1, 400 do
			local piece = GearMath.roll(Config, rng, "Mythic", 50, { gadget = i % 2 == 0 })
			local slot = GearMath.slotName(Config, piece)
			check(slot ~= "gadget" and piece.gadget == 0, "never the gadget slot")
			check(GearMath.isMythic(Config, piece), "is Mythic")
			check(#piece.bonus == 3, "3 bonuses")
			local main = G.slots[slot].main
			local mainIdx = table.find(G.stats, main)
			local seen = {}
			local sum = piece.main
			for _, b in piece.bonus do
				check(b[1] ~= mainIdx and not seen[b[1]], "bonuses differ from the main stat and each other")
				seen[b[1]] = true
				check(b[2] > 0, "a bonus is worth something")
				sum += b[2]
			end
			check(piece.main > 0, "a main stat")
			check(sum == GearMath.baseBudget(Config, slot, "Mythic", 50), "the budget is kept")
			check(piece.perk >= 1 and piece.perk <= #G.perkOrder, "a perk from the perk list")
			check(G.perks[G.perkOrder[piece.perk]] ~= nil, "a real perk")
			check(piece.style > 0, "a look")
		end
		local worn = {
			GearMath.roll(Config, rng, "Mythic", 50, { slot = "head" }),
			GearMath.roll(Config, rng, "Legendary", 50, { slot = "chest" }),
		}
		local t = GearMath.totals(Config, worn)
		check(t.mythic == 1, "totals count the Mythic pieces worn")
		check(t.perks[G.perkOrder[worn[1].perk]] == true, "its perk is on")
		check(GearMath.totals(Config, { worn[2] }).mythic == 0, "none without one")
		local lines = GearMath.describe(Config, worn[1])
		check(#lines >= 5, "the card lists main, 3 bonuses and the perk")
	end)

	test("Mythic: a full stash keeps a new Mythic; the save holds the Mythic pity (v21)", function()
		local p = ProfileSchema.default()
		local rng = Rng.new(11)
		for _ = 1, G.stashCap do
			Inventory.add(Config, p, GearMath.roll(Config, rng, "Rare", 30))
		end
		local first = p.stash[1]
		p.characters[1].equipment[first.slot] = first.id -- worn: never the one salvaged
		local dust = p.currency.dust
		local kind, stored, got = Inventory.add(Config, p, GearMath.roll(Config, rng, "Mythic", 50))
		check(kind == "stashed" and Inventory.find(p, stored.id) ~= nil, "the Mythic is stashed")
		check(#p.stash == G.stashCap, "the stash stays at its cap")
		check(got > 0 and p.currency.dust == dust + got, "the weakest piece became Dust")
		check(Inventory.find(p, first.id) ~= nil, "a worn piece is never the one salvaged")
		local k2 = Inventory.add(Config, p, GearMath.roll(Config, rng, "Rare", 30))
		check(k2 == "salvaged", "other tiers still salvage on a full stash")
		-- the save
		check(ProfileSchema.VERSION >= 21, "save v21")
		check(ProfileSchema.default().pity.mythic == 0, "a new save starts at 0")
		local old = ProfileSchema.default()
		old.version = 20
		old.pity = { epic = 3, legendary = 9 }
		local back = ProfileSchema.load(old)
		check(back.version == ProfileSchema.VERSION, "migrated to today's version")
		check(
			back.pity.mythic == 0 and back.pity.epic == 3 and back.pity.legendary == 9,
			"v20 pity kept, mythic 0"
		)
		local bad = ProfileSchema.default()
		bad.pity.mythic = -5
		check(ProfileSchema.load(bad).pity.mythic == 0, "repair clamps a bad counter")
		local keep = ProfileSchema.default()
		keep.pity.mythic = 12
		check(ProfileSchema.load(keep).pity.mythic == 12, "a good counter is kept")
	end)

	test("Mythic: the red aura is capped per preset, nearest first, and everyone sees it", function()
		local A = G.mythic.aura
		check(
			A.heroes.low <= A.heroes.medium and A.heroes.medium <= A.heroes.high,
			"caps grow with the preset"
		)
		check(A.rate.low <= A.rate.medium and A.rate.medium <= A.rate.high, "rates grow with the preset")
		check(A.heroes.high <= 16 and A.rate.high <= 12, "cheap: at most 16 heroes x 12 motes a second")
		local heroes = { { 1, 0 } } -- the local hero (distance 0)
		for i = 2, 30 do
			table.insert(heroes, { i, (31 - i) * 4 }) -- 4 to 116 studs, the furthest listed first
		end
		table.insert(heroes, { 99, A.range + 1 }) -- out of range
		for _, preset in { "low", "medium", "high" } do
			local ids, rate = GearMath.auraPick(Config, preset, heroes)
			check(#ids == A.heroes[preset], preset .. ": capped at " .. A.heroes[preset])
			check(ids[1] == 1, preset .. ": your own hero first")
			check(ids[2] == 30, preset .. ": then the nearest")
			check(table.find(ids, 99) == nil, preset .. ": never past the range")
			check(rate == A.rate[preset], preset .. ": the preset's rate")
		end
		local few = GearMath.auraPick(Config, "high", { { 5, 10 }, { 6, 20 } })
		check(#few == 2, "fewer heroes than the cap: all drawn")
		local unknown = GearMath.auraPick(Config, "ultra", heroes)
		check(#unknown == A.heroes.medium, "an unknown preset uses medium")
		-- the wiring: the server sets the Mythic attribute from what is worn; AuraFx draws it (placeholder art)
		check(
			has("src/server/Services/GearService.luau", 'player:SetAttribute("Mythic", mythic)'),
			"attribute set"
		)
		check(has("src/client/Fx/AuraFx.luau", 'GetAttribute("Mythic")'), "AuraFx reads it")
		check(
			has("src/client/Fx/AuraFx.luau", "GearMath.auraPick(Config, QualityController.name"),
			"per preset"
		)
		check(has("src/client/Fx/AuraFx.luau", "MythicMotes"), "the Mythic motes use the uploaded glow sheet")
		check(has("src/client/Ui/GearScreen.luau", "GearMath.isMythic(Config, piece)"), "the card names it")
	end)
end
