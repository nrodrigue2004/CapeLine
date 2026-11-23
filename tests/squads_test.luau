-- Squads polish (Everything Left 483, 2026-11-23): mates' health and Downed on the squad list, distance, LOOKING
-- FOR A SQUAD. ONLY="Squads polish" runs these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local Remotes = require("../src/shared/Remotes")

	test("Squads polish: health, Downed and looking for a squad are wired", function()
		local Q = Config.Squad
		for _, k in { "downed", "lookingOff", "lookingOn", "look", "stop", "tag" } do
			check(type(Q.text[k]) == "string" and #Q.text[k] <= 40, "text " .. k)
		end
		local r = (Remotes :: any).SquadLooking
			or ((Remotes :: any).list and (Remotes :: any).list.SquadLooking)
		check(r ~= nil and r.dir == "C2S" and r.rate <= 1, "SquadLooking remote, rate limited")
		local svc = fs.readFile("src/server/Services/SquadService.luau")
		check(string.find(svc, "hp = if hero", 1, true) ~= nil, "health in the squad packet")
		check(
			string.find(svc, "down = if hero and hero.downed", 1, true) ~= nil,
			"Downed in the squad packet"
		)
		check(string.find(svc, "DeathService.Downed:Connect", 1, true) ~= nil, "Downed sent at once")
		check(string.find(svc, '"LookingForSquad", nil', 1, true) ~= nil, "the tag clears on joining")
		local hud = fs.readFile("src/client/Ui/SquadHud.luau")
		check(string.find(hud, "SquadClient.Moved:Connect(drawList)", 1, true) ~= nil, "the list redraws")
		check(string.find(hud, "Q.text.tag", 1, true) ~= nil, "tagged in the server list")
		check(
			string.find(
				fs.readFile("src/client/Controllers/SquadClient.luau"),
				"SquadClient.health[m.userId]",
				1,
				true
			) ~= nil,
			"kept on the device"
		)
	end)
end
