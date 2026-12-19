-- gaps132 (nate: "make it easier to get up crane towers. like this is difficult for everyone except flight to get
-- up"): a lift at the foot of each Docks crane and Crane Tower (Shared.CraneLifts, CraneLiftService).
-- ONLY="Gaps132" runs just these.
return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local WorldMap = require("../src/shared/WorldMap")
	local MapSites = require("../src/shared/MapSites")
	local CraneLifts = require("../src/shared/CraneLifts")

	test("Gaps132 cranes: a lift up every Docks crane and Crane Tower", function()
		local world = WorldMap.build(Config, 202647)
		local l = MapSites.layout(Config, world, "tower")
		local top = l and l.points and l.points.top
		check(top ~= nil, "Crane Tower's deck point")
		local lifts = CraneLifts.list(Config, world, top, function(x, z)
			return WorldMap.heightAt(world, x, z)
		end)
		local cranes, tower = 0, 0
		for _, lf in lifts do
			if lf.name == "Dock Crane" then
				cranes += 1
			else
				tower += 1
			end
			local rise = lf.top[2] - lf.foot[2]
			check(rise > 60, string.format("%s rises %.0f studs", lf.name, rise))
			local ground = WorldMap.heightAt(world, lf.foot[1], lf.foot[3])
			check(
				math.abs(ground - lf.foot[2]) < 2,
				string.format("%s's foot on the ground (%.1f vs %.1f)", lf.name, lf.foot[2], ground)
			)
			local flat = math.sqrt((lf.top[1] - lf.foot[1]) ^ 2 + (lf.top[3] - lf.foot[3]) ^ 2)
			check(flat < 60, string.format("%s's top over its foot (%.0f studs away)", lf.name, flat))
		end
		check(cranes == Config.City.docks.cranes.count, cranes .. " crane lifts")
		check(tower == 1, "Crane Tower's lift")
		local svc = fs.readFile("src/server/Services/CraneLiftService.luau")
		check(
			string.find(svc, "SafehouseService.place(", 1, true) ~= nil,
			"the ride places the hero as the Hall's lift does"
		)
		check(string.find(svc, "Enum.KeyCode.ButtonX", 1, true) ~= nil, "a gamepad key")
		local boot = fs.readFile("src/server/init.server.luau")
		check(string.find(boot, 'boot("CraneLiftService"', 1, true) ~= nil, "booted")
	end)
end
