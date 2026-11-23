-- Hero Pass season 2, Riptide (Everything Left 453, Lane B 2026-11-23, own file): the v19 save (travel styles past
-- id 31), the season's styles worn and owned, its pieces, emotes and props. ONLY="Season 2" runs just these.
-- Called from tests/run.luau.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local P = require("../src/shared/ProfileSchema")
	local TravelStyleRules = require("../src/shared/TravelStyleRules")
	local PassRules = require("../src/shared/PassRules")

	test("Season 2: the v19 save holds travel styles 31 to 40 and slot 8, old saves keep theirs", function()
		check(P.VERSION >= 19, "save v19")
		local fresh = P.default()
		check(#fresh.mmo.travel == 2, "two words of travel bits")
		for id = 31, 40 do
			check(TravelStyleRules.give(fresh, id), "style " .. id .. " is given")
			check(TravelStyleRules.owned(Config, fresh, id), "and owned")
		end
		-- a v18 save: one word with styles 5 and 30 owned, a hero wearing slot 6 for flight
		local old = P.default()
		old.version = 18
		old.mmo.travel = { bit32.bor(bit32.lshift(1, 5), bit32.lshift(1, 30)) }
		local c = P.newCharacter()
		c.mmo.travel = { 6, 0, 0, 0, 0 }
		old.characters = { c }
		local loaded = P.load(old)
		check(#loaded.mmo.travel == 2 and loaded.mmo.travel[2] == 0, "the new word starts empty")
		check(
			TravelStyleRules.owned(Config, loaded, 5) and TravelStyleRules.owned(Config, loaded, 30),
			"the old styles are kept"
		)
		check(loaded.characters[1].mmo.travel[1] == 6, "the worn slot is kept")
		-- slot 8 survives a save and load; slot 9 does not exist
		loaded.characters[1].mmo.travel[1] = 8
		loaded.characters[1].mmo.travel[2] = 9
		local again = P.load(loaded)
		check(again.characters[1].mmo.travel[1] == 8, "slot 8 is kept")
		check(again.characters[1].mmo.travel[2] == 0, "slot 9 is cleaned")
		-- wearing a season 2 style needs owning it
		local mi = 1
		local m = Config.Move.mobilityOrder[mi]
		check(not TravelStyleRules.canWear(Config, P.default(), m, 8), "not owned")
		check(TravelStyleRules.canWear(Config, fresh, m, 8), "owned: wearable")
	end)

	test("Season 2: the Remotes take slot 8 and the pass's claims grant the new styles", function()
		local fs = require("@lune/fs")
		local remotes = fs.readFile("src/shared/Remotes.luau")
		check(
			string.find(remotes, 'TravelStyleSet = { dir = "C2S", schema = { n(1, 5), n(0, 8) }', 1, true)
				~= nil,
			"TravelStyleSet takes slots up to 8"
		)
		local d = PassRules.data(Config.Pass, 2)
		check(d ~= nil and d.name == "Season Two: Riptide", "season 2 is Riptide")
		local ids = {}
		for _, rows in { d.free, d.paid } do
			for _, r in rows do
				if r and r.kind == "travel" then
					table.insert(ids, r.v)
				end
			end
		end
		table.sort(ids)
		check(#ids == 10 and ids[1] == 31 and ids[10] == 40, "styles 31 to 40 on the pass")
	end)
end
