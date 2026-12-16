-- The park chains' sites (2026-11-27, Lane B): a side quest site by one of the city park's places (`park`, a
-- Config.Park.places id, and `spot` from its middle), its giver on the paving round it, the goals and races on the
-- park's own paths (SideQuestService parkSpot and parkPath). Called from tests/run.luau:
--   require("./park_sites_test")({ test = test, check = check, Config = Config })
-- ONLY="Park sites" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local SideQuestSites = require("../src/shared/SideQuestSites")
	local ParkLayout = require("../src/shared/ParkLayout")
	local SQ = Config.SideQuests

	local function has(path: string, text: string): boolean
		return string.find(fs.readFile(path), text, 1, true) ~= nil
	end

	test(
		"Park sites: each stands dry on the paving by its place, clear of every structure, inside the wall",
		function()
			local park = ParkLayout.build(Config)
			local n = 0
			for id, st in SQ.sites do
				if SideQuestSites.isPark(st) then
					n += 1
					check(st.district == "Park", id .. " is in the Park district")
					local b, door = SideQuestSites.place(Config, nil, id)
					check(b ~= nil and door ~= nil, id .. " resolves")
					if b and door then
						check(
							SideQuestSites.parkPaving(Config, door.x, door.z) ~= nil,
							id .. " stands on the paving"
						)
						check(
							SideQuestSites.inPark(Config, door.x, door.z, 20),
							id .. " is inside the park's wall"
						)
						local top, _, water = ParkLayout.column(park, door.x, door.z)
						check(water == nil and top >= -0.1, id .. " is on dry ground")
						for _, s in park.solid do
							local inside = math.abs(door.x - s.cx) < s.sx / 2 + 3
								and math.abs(door.z - s.cz) < s.sz / 2 + 3
							check(
								not inside,
								id .. " is clear of a structure's box at " .. s.cx .. ", " .. s.cz
							)
						end
						check(door.y == Config.City.ground.y + 0.4, id .. "'s giver on the paving's top")
						check(math.abs(door.fx) + math.abs(door.fz) == 1, id .. " faces out from its place")
						-- the goals' paths: a park group finds its path points near
						local near = 0
						for _, r in park.routes do
							for _, q in r.pts do
								if math.sqrt((q[1] - door.x) ^ 2 + (q[2] - door.z) ^ 2) <= 160 then
									near += 1
								end
							end
						end
						check(near >= 20, id .. " has the park's paths near for its goals (" .. near .. ")")
						-- apart from every other park site (60: the bandshell's lawn and the fountain terrace are the Mall's two
						-- ends, their givers 64 apart; each giver and sign stays its own)
						for id2, st2 in SQ.sites do
							if id2 ~= id and SideQuestSites.isPark(st2) then
								local o = SideQuestSites.park(Config, nil, id2)
								check(
									o ~= nil and math.sqrt((o.x - door.x) ^ 2 + (o.z - door.z) ^ 2) >= 60,
									id .. " and " .. id2 .. " stand apart"
								)
							end
						end
					end
				end
			end
			check(n >= 1, "the park has its sites (" .. n .. ")")
			check(table.find(SQ.districts, "Park") ~= nil, "Park is a side quest district")
			-- the validation's own checks catch a park site off its paving (SideQuestPlan.validate, parkSite)
			local c = Config.Park.places.Carousel
			check(SideQuestSites.parkPaving(Config, c.x, c.z + 60) == nil, "a spot off the paving is caught")
			check(
				not SideQuestSites.inPark(Config, -40, -500, 20),
				"a spot outside the park's wall is caught"
			)
			check(
				has("src/shared/SideQuestPlan.luau", "its spot is off the park's paving"),
				"the validation checks it"
			)
		end
	)

	test(
		"Park sites: the server stands the giver there and runs the goals and races on the park's paths",
		function()
			local sv = "src/server/Services/SideQuestService.luau"
			check(
				has(sv, "park = SideQuestSites.inPark(Config, home.X, home.Z, 20)"),
				"a park group knows it"
			)
			check(
				has(sv, "return if g.park then parkSpot(at, range) else streetSpot(at, range)"),
				"its goals on the paths"
			)
			check(
				has(sv, "local paths = g.park and not roofs and parkPath("),
				"its race rings along the paths"
			)
			check(has(sv, 'elseif k == "chase" and g.park then'), "its chase down the paths")
			check(has("src/client/Ui/Journal.luau", "Park = Config.Park.name"), "the Journal names the park")
			-- the park chain's steps use only kinds that work on the paths (no roofs to reach, no one to fly down)
			for _, ch in SQ.chains do
				if ch.district == "Park" then
					for i, step in ch.steps do
						for _, side in { "hero", "villain" } do
							local s = if step[side] == "same" then step.hero else step[side]
							check(
								s.kind ~= "carry" and s.kind ~= "reach" and not s.course,
								ch.id
									.. " step "
									.. i
									.. " "
									.. side
									.. ": "
									.. s.kind
									.. " works in the park"
							)
						end
					end
				end
			end
		end
	)
end
