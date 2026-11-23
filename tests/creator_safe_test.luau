-- Creator god mode (EL 893, nate 2026-11-23: "im getting attacked in the character creator", "maybe jsut give player
-- god mode during character creation"): while the creator is open the hero takes no damage and every robot loses
-- it; the device closing it, a cast or the time cap ends it. The wire is checked in the sources (the services need
-- Roblox). Called from tests/run.luau.
local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	test("Creator god mode: no damage and no robots while the creator is open", function()
		local Remotes = require("../src/shared/Remotes")
		local hs = fs.readFile("src/server/Services/HeroService.luau")
		local cs = fs.readFile("src/server/Services/CreatorService.luau")
		local cb = fs.readFile("src/server/Services/CombatService.luau")
		local ui = fs.readFile("src/client/Ui/CreatorScreen.luau")
		check(Config.Creator.safe and Config.Creator.safe.maxSeconds > 0, "a time cap")
		check(
			Remotes.CreatorShut ~= nil and Remotes.CreatorShut.dir == "C2S",
			"the device says when it closes"
		)
		check(
			string.find(hs, "if HeroService.creatorSafe(hero, now) then\n\t\treturn 0", 1, true) ~= nil,
			"no damage"
		)
		check(
			string.find(hs, "and not HeroService.creatorSafe(hero, now)", 1, true) ~= nil,
			"robots lose the hero"
		)
		check(
			string.find(cs, "hero.creatorSafe = os.clock() + Config.Creator.safe.maxSeconds", 1, true) ~= nil,
			"opening it starts it"
		)
		check(string.find(cs, 'Net.on("CreatorShut"', 1, true) ~= nil, "closing it ends it")
		check(
			string.find(cb, "hero.creatorSafe = nil -- (EL 893) a cast ends", 1, true) ~= nil,
			"a cast ends it"
		)
		check(string.find(ui, 'Net.send("CreatorShut")', 1, true) ~= nil, "the creator sends it on close")
	end)
end
