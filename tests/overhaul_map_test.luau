-- The 3x map (nate, 2026-12-24/25: "Let's do 3x our map", "I'm scared this will break main quests or side quests"; notes/
-- Duet Overhaul Doc.md 3B): its size, the new districts' data, and every side quest's place in many weeks' maps (the
-- missions' places are tests/mapsites_test.luau). Called from tests/run.luau; ONLY="Overhaul map" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local WorldMap = require("../src/shared/WorldMap")
	local WorldGen = require("../src/shared/WorldGen")
	local HeightMap = require("../src/shared/HeightMap")
	local MapPlan = require("../src/shared/MapPlan")
	local GrownDistricts = require("../src/shared/GrownDistricts")
	local SideQuestSites = require("../src/shared/SideQuestSites")
	local Travel = require("../src/shared/Travel")
	local City, W = Config.City, Config.World

	-- (a worker on one district sets GROWN=<id> to check only its own)
	local WEEKS = { 202652, 202701, 202708, 202715, 202722, 202734, 202741, 202749 }

	test("Overhaul map: three times the land, every rectangle on the tile grid", function()
		local old = 4800 * 4800
		local now = City.mapSize * City.mapSize
		check(now / old >= 3 and now / old < 3.3, string.format("%.2fx the old map", now / old))
		check(W.tiles * City.tile == City.mapSize, "the tiles cover the map")
		local list = {}
		for id, d in City.districts do
			table.insert(list, { id = id, d = d })
		end
		for i, a in list do
			for j = i + 1, #list do
				local b = list[j]
				local over = a.d.minX < b.d.maxX
					and a.d.maxX > b.d.minX
					and a.d.minZ < b.d.maxZ
					and a.d.maxZ > b.d.minZ
				check(not over, a.id .. " and " .. b.id .. " overlap")
			end
		end
		check(#City.grown == 6, "six new districts")
		for _, id in City.grown do
			local d = City.districts[id]
			for _, v in { d.minX, d.maxX, d.minZ, d.maxZ } do
				check(v % City.tile == 0, id .. " sits on the tile grid")
			end
			check(W.zoneFloor[id] ~= nil, id .. " has a level")
		end
	end)

	test(
		"Overhaul map: each new district is legal, stays inside itself and has its beacon and safehouse",
		function()
			local clear = {}
			for _, s in W.safehouses do
				if s.x then
					table.insert(clear, { x = s.x, z = s.z, r = W.safehouse.pad * 0.75 })
				end
			end
			for _, id in City.grown do
				local d = City.districts[id]
				local a = GrownDistricts.district(Config, id, clear)
				local b = GrownDistricts.district(Config, id, clear)
				check(#a.boxes == #b.boxes and #a.props == #b.props, id .. " is the same on every server")
				local n, bad = 0, nil
				for _, plan in GrownDistricts.split(Config, id, a.boxes) do
					for _, x in plan.boxes do
						n += 1
						if
							not (
								x.sx > 0
								and x.sy > 0
								and x.sz > 0
								and x.sx <= 2048
								and x.sy <= 2048
								and x.sz <= 2048
							)
						then
							bad = bad or x.kind .. " size"
						end
						if City.palette[x.color] == nil then
							bad = bad or x.kind .. " colour " .. tostring(x.color)
						end
						-- (only a pier over the sea and a bridge may leave it)
						if
							x.kind == "building"
							and (x.cx < d.minX or x.cx > d.maxX or x.cz < d.minZ or x.cz > d.maxZ)
						then
							bad = bad or "a building outside it"
						end
					end
				end
				check(bad == nil, id .. ": " .. tostring(bad))
				check(n <= 9000, string.format("%s has %d parts (9,000 at most)", id, n))
				local safe, beacon = 0, 0
				for _, s in W.safehouses do
					if s.district == id then
						safe += 1
						check(
							s.x > d.minX and s.x < d.maxX and s.z > d.minZ and s.z < d.maxZ,
							s.name .. " stands in its district"
						)
					end
				end
				for _, k in W.beacons do
					if k.spot == id .. "Beacon" then
						beacon += 1
					end
				end
				check(safe >= 1 and beacon == 1, id .. " has a safehouse and a beacon")
			end
		end
	)

	test("Overhaul map: every side quest has a place it can be reached at, eight different weeks", function()
		for _, seed in WEEKS do
			local world = WorldMap.build(Config, seed)
			SideQuestSites.warm(Config, world)
			local at = {}
			for id, st in Config.SideQuests.sites do
				local b, door = SideQuestSites.place(Config, world, id)
				check(b ~= nil, seed .. ": " .. id .. " has a place")
				if b and door then
					at[id] = b
					local half = City.mapSize / 2
					-- (the hub's own sites did not move: their doors are checked with their chains)
					local out = st.district == "Suburbs"
						or st.district == "Farmland"
						or st.district == "Coast"
					if out and st.farm ~= "field" and not SideQuestSites.isDeep(st) then
						check(
							math.abs(door.x) < half and math.abs(door.z) < half,
							seed .. ": " .. id .. " on the map"
						)
						-- the giver's step: open ground (or the site's own floor), never inside a building
						local h = HeightMap.at(world.heights, door.x + door.fx * 4, door.z + door.fz * 4)
						local floor = (door :: any).y or City.ground.y
						check(
							h <= floor + 4,
							string.format(
								"%d: %s's way in is open (%.0f, %.0f is %.0f high)",
								seed,
								id,
								door.x,
								door.z,
								h
							)
						)
					end
				end
			end
		end
	end)

	test("Overhaul map: the map screen draws every new district from the layout as it is", function()
		check(fs.isFile("art/map/grown.luau"), "its writer is in the repo")
		for _, id in City.grown do
			local d = GrownDistricts.district(Config, id, {})
			local want = MapPlan.footprints(City, d.boxes, 130)
			local have = Config.MapGrown[id] or {}
			local same = #want == #have and #have > 0
			for i, r in want do
				for k = 1, 5 do
					same = same and have[i] ~= nil and have[i][k] == r[k]
				end
			end
			check(same, id .. "'s map drawing is fresh (lune10 run tests/lune10.luau art/map/grown.luau)")
		end
		local names = {}
		for _, l in MapPlan.labels(City, W, {}) do
			check(names[l.text] == nil, l.text .. " is named once")
			names[l.text] = true
		end
		for _, t in { "SUBURBS", "FARMLAND", "THE WILDS", "CITY BLOCKS", "COAST" } do
			check(names[t], t .. " is named")
		end
	end)

	test("Overhaul map: a save keeps every new beacon and safehouse", function()
		local ProfileSchema = require("../src/shared/ProfileSchema")
		local p = ProfileSchema.default()
		local c = ProfileSchema.newCharacter()
		for _, b in W.beacons do
			c.beacons = Travel.add(c.beacons, b.id)
		end
		for _, s in W.safehouses do
			c.safehouses = Travel.add(c.safehouses, s.id)
		end
		c.lastSafehouse = W.safehouses[#W.safehouses].id
		p.characters = { c }
		local r = ProfileSchema.load(p).characters[1]
		check(Travel.count(r.beacons) == #W.beacons, "all " .. #W.beacons .. " beacons kept")
		check(Travel.count(r.safehouses) == #W.safehouses, "all " .. #W.safehouses .. " safehouses kept")
		check(r.lastSafehouse == c.lastSafehouse, "and the last one visited")
		check(WorldGen.ring(W, 0, 0) == W.hubFirst, "the hub stays in the middle")
	end)
end
