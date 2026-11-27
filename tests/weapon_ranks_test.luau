-- Weapon ranks (nate 2026-11-21, card "Mix": "Mastery from use opens each skill, then you rank it up in the
-- POWERS screen like a power"). Run by tests/run.luau (ONLY=WeaponRanks runs this file):
--   require("./weapon_ranks_test")({ test = test, check = check, Config = Config })

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local AbilityRules = require("../src/shared/AbilityRules")
	local A, W = Config.Abilities, Config.Weapons
	local M = W.mastery

	-- the first weapon with all four skills
	local wid
	for id, _rows in W.skills do
		if A.list["W" .. id .. "V"] and (wid == nil or id < wid) then
			wid = id
		end
	end

	test("WeaponRanks: Mastery opens, points and Credits rank, rank 1 free", function()
		check(wid ~= nil, "a weapon with Z X C V")
		local idX = "W" .. wid .. "X"
		local hero = {
			level = 30,
			startSet = A.defaultLoadout.set,
			ranks = {},
			bonusPoints = 0,
			credits = 10 ^ 9,
			weapon = wid,
			weaponMastery = 0,
		}
		local ok, why = AbilityRules.canRank(Config, hero, idX)
		check(not ok and why == "mastery", "X shut before Mastery " .. M.skills.X .. ": " .. tostring(why))
		hero.weaponMastery = M.skills.X * M.perLevel
		local ok2, why2, pts, cr = AbilityRules.canRank(Config, hero, idX)
		check(ok2, "X ranks once open: " .. tostring(why2))
		local p2, c2 = AbilityRules.rankCost(Config, idX, 2)
		check(pts == p2 and cr == c2, "first bought rank is rank 2's cost")
		-- another weapon's skill can't be ranked
		hero.weapon = wid + 1
		local ok3, why3 = AbilityRules.canRank(Config, hero, idX)
		check(not ok3 and why3 == "weapon", "only the carried weapon ranks: " .. tostring(why3))
		hero.weapon = wid
		-- rank 1 is free: spent counts only bought ranks, and weapon skills never count as borrowed
		hero.ranks[idX] = 1
		check(AbilityRules.pointsSpent(Config, hero.ranks, hero.startSet) == 0, "rank 1 costs nothing")
		check(AbilityRules.creditsSpent(Config, hero.ranks, hero.startSet) == 0, "rank 1 costs no Credits")
		hero.ranks[idX] = 3
		check(
			AbilityRules.pointsSpent(Config, hero.ranks, hero.startSet)
				== (AbilityRules.rankCost(Config, idX, 2)) + (AbilityRules.rankCost(Config, idX, 3)),
			"ranks 2 and 3 are paid"
		)
		check(AbilityRules.borrowed(Config, hero.ranks, hero.startSet) == 0, "weapon skills are not borrowed")
		hero.ranks[idX] = AbilityRules.maxRank(A.list[idX])
		local ok4, why4 = AbilityRules.canRank(Config, hero, idX)
		check(not ok4 and why4 == "max rank", "stops at max rank")
		-- M1 has no ranks
		check(not AbilityRules.canRank(Config, hero, "W" .. wid .. "M1"), "M1 has no ranks")
	end)

	test("WeaponRanks: a rank hits harder like a power's", function()
		local idZ = "W" .. wid .. "Z"
		local e1 = AbilityRules.effective(Config, idZ, 1)
		local e3 = AbilityRules.effective(Config, idZ, 3)
		local d1, d3 = e1.coeff, e3.coeff
		check(
			d1 ~= nil and d3 ~= nil and d3 > d1,
			string.format("rank 3 coeff %s > rank 1 %s", tostring(d3), tostring(d1))
		)
	end)

	test("WeaponRanks: the POWERS screen has the WEAPON tab and the server ranks from rank 1", function()
		local ui = fs.readFile("src/client/Ui/LoadoutScreen.luau")
		check(string.find(ui, '"WeaponTab"', 1, true) ~= nil, "WEAPON tab")
		check(string.find(ui, "MASTERY %d/%d OPENS IT", 1, true) ~= nil, "Mastery lock text")
		local sv = fs.readFile("src/server/Services/AbilityService.luau")
		check(
			string.find(sv, "AbilityRules.weaponRank(hero.ranks, id)", 1, true) ~= nil,
			"server starts weapon ranks at 1"
		)
	end)

	test("CrossClass: up to 2 skills from any other class from level 25 (nate 2026-11-21 03:07Z)", function()
		local main = "Volt"
		local other = {} -- skills of other archetypes' paths
		for _, id in A.order do
			local row = A.list[id]
			if row.slot == "skill" and AbilityRules.isCross(Config, row.set, main) and #other < 3 then
				table.insert(other, id)
			end
		end
		check(#other == 3, "three skills of other classes")
		local hero = { level = 24, startSet = main, ranks = {}, bonusPoints = 99, credits = 10 ^ 9 }
		local ok, why = AbilityRules.canRank(Config, hero, other[1])
		check(not ok and why == "set locked", "shut before level 25: " .. tostring(why))
		hero.level = 25
		check((AbilityRules.canRank(Config, hero, other[1])), "open at 25")
		hero.ranks[other[1]], hero.ranks[other[2]] = 1, 1
		check(AbilityRules.crossBorrowed(Config, hero.ranks, main) == 2, "two counted")
		local ok3, why3 = AbilityRules.canRank(Config, hero, other[3])
		check(not ok3 and why3 == "cross limit", "a third is refused: " .. tostring(why3))
		check((AbilityRules.canRank(Config, hero, other[1])), "a learned one still ranks up")
		check(AbilityRules.borrowed(Config, hero.ranks, main) == 2, "inside the borrow limit")
		-- the basic and the super stay the main path's
		local sup
		for _, id in A.order do
			if A.list[id].slot == "super" and AbilityRules.isCross(Config, A.list[id].set, main) then
				sup = id
				break
			end
		end
		local ok4, why4 = AbilityRules.canRank(Config, hero, sup)
		check(not ok4 and why4 == "main path only", "another class's super is refused: " .. tostring(why4))
		local hs = fs.readFile("src/server/Services/HeroService.luau")
		check(string.find(hs, 'row.set == "Weapon"', 1, true) ~= nil, "a rejoin keeps weapon ranks")
		check(
			string.find(hs, "open = cross < (Config.Abilities.crossMax or 0)", 1, true) ~= nil, -- (polish pass 7: kept ones count)
			"a rejoin keeps 2 cross skills"
		)
	end)
end
