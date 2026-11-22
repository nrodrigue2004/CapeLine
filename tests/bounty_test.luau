-- Player bounties (spec Phase 2: "bounties on players (high Infamy and win streaks)"; missions lane sweep
-- 2026-11-22, Everything Left 358 and 491). What this proves headless: a bounty sits only on a flagged player
-- (PvP stays opt-in), from a PvP win streak of 3 or more or a notorious villain's Infamy rank, capped; collecting
-- one pays Credits and Fame cut by the win's anti-farming factor (a traded or farmed win pays nothing); the
-- loser pays nothing extra and its streak ends; every device shows the price. ONLY="Bounty" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local PvpRules = require("../src/shared/PvpRules")
	local B = Config.Pvp.bounty

	test("Bounty: who carries one and how much", function()
		check(PvpRules.bounty(Config, false, 10, "villain", 10) == 0, "never on an unflagged player")
		check(PvpRules.bounty(Config, true, B.streakAt - 1, "hero", 1) == 0, "no bounty before the streak")
		check(PvpRules.bounty(Config, true, B.streakAt, "hero", 1) == B.base, "the first streak step")
		check(
			PvpRules.bounty(Config, true, B.streakAt + 2, "hero", 1) == B.base + 2 * B.step,
			"each win past it adds a step"
		)
		check(PvpRules.bounty(Config, true, 0, "villain", B.infamyRank) == B.infamy, "a notorious villain")
		check(PvpRules.bounty(Config, true, 0, "hero", 10) == 0, "Fame is never a bounty (only Infamy)")
		check(PvpRules.bounty(Config, true, 0, "villain", B.infamyRank - 1) == 0, "a lesser villain")
		check(PvpRules.bounty(Config, true, 99, "villain", 10) == B.max, "capped")
		check(Config.Pvp.fame.ranks[B.infamyRank] ~= nil, "the Infamy rank exists")
	end)

	test("Bounty: collecting it follows the anti-farming rules", function()
		local c, f = PvpRules.bountyPay(Config, 300, 1)
		check(c == 300 and f == Config.Pvp.fame.bounty, "a clean win pays it all")
		c, f = PvpRules.bountyPay(Config, 300, 0.5)
		check(c == 150 and f == math.floor(Config.Pvp.fame.bounty * 0.5), "a same-side win pays half")
		c, f = PvpRules.bountyPay(Config, 300, 0)
		check(c == 0 and f == 0, "a farmed or traded win pays nothing")
		c, f = PvpRules.bountyPay(Config, 0, 1)
		check(c == 0 and f == 0, "no bounty, nothing extra")
		check(PvpRules.fameFor(Config, "bounty", "villain") == Config.Pvp.fame.bounty, "Infamy too")
	end)

	test("Bounty: the server keeps the streak and every device shows the price", function()
		local flag = fs.readFile("src/server/Services/FlagService.luau")
		check(string.find(flag, 'player:SetAttribute("Bounty"', 1, true) ~= nil, "the price as an attribute")
		check(string.find(flag, 'id = "bounty"', 1, true) ~= nil, "a toast when it is posted or grows")
		check(
			string.find(flag, "streaks[hero.id] = nil", 1, true) ~= nil,
			"a defeat or leaving ends the streak"
		)
		local death = fs.readFile("src/server/Services/DeathService.luau")
		local read = string.find(death, "local bounty = FlagService.bountyOf(loser)", 1, true)
		local ends = string.find(death, "FlagService.noteLoss(loser)", 1, true)
		check(read ~= nil and ends ~= nil and read < ends, "the bounty is read before the defeat ends it")
		check(
			string.find(death, "PvpRules.bountyPay(Config, loserBounty or 0, factor)", 1, true) ~= nil,
			"paid"
		)
		check(
			string.find(death, "FlagService.noteWin(winner)", 1, true) ~= nil,
			"a paid win adds to the streak"
		)
		check(
			string.find(death, 'player:GetAttribute("Bounty")', 1, true) ~= nil,
			"logging out still pays it"
		)
		check(
			string.find(death, "EconomyService.takeOnHand(loserProfile, loserPlayer, loss)", 1, true) ~= nil
				and string.find(death, "takeOnHand(loserProfile, loserPlayer, loss + ", 1, true) == nil,
			"the loser pays no more than a normal defeat"
		)
		local plates = fs.readFile("src/client/Ui/Plates.luau")
		check(string.find(plates, '"BOUNTY " .. Kit.comma(bounty)', 1, true) ~= nil, "the plate shows it")
		local toasts = fs.readFile("src/client/Ui/Toasts.luau")
		check(string.find(toasts, 'id == "bounty"', 1, true) ~= nil, "the toast reads it")
		local hud = fs.readFile("src/client/Ui/PvpHud.luau")
		check(string.find(hud, '"BOUNTY +"', 1, true) ~= nil, "the win card shows it collected")
	end)
end
