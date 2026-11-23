-- The city's hangouts (Everything Left 737, own file): Config.Hangouts, Shared.HangoutLayout, the server's
-- HangoutService and the device's HangoutClient. ONLY="Hangouts" runs just these. Called from tests/run.luau.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local WorldMap = require("../src/shared/WorldMap")
	local HangoutLayout = require("../src/shared/HangoutLayout")
	local SideQuestSites = require("../src/shared/SideQuestSites")
	local PocketLayout = require("../src/shared/PocketLayout")
	local HqRules = require("../src/shared/HqRules")
	local PeopleLooks = require("../src/shared/PeopleLooks")
	local MusicPlan = require("../src/shared/MusicPlan")
	local H = Config.Hangouts

	local function flat(ax: number, az: number, bx: number, bz: number): number
		return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
	end

	test(
		"Hangouts: nate's four (diner, Syndicate bar, Vigil rec room, Crane Tower's lobby), each with a door",
		function()
			check(H.on, "hangouts are on")
			check(#H.order == 4, "four hangouts")
			check(
				H.rooms.bar.side == "villain" and H.rooms.bar.district == "Docks",
				"the bar is the Syndicate's, in the Docks"
			)
			check(
				H.rooms.rec.side == "hero" and H.rooms.rec.district == "Uptown",
				"the rec room is the Vigil's, in Uptown"
			)
			check(
				H.rooms.diner.side == nil and H.rooms.lobby.side == nil,
				"the diner and the lobby are for everyone"
			)
			local tower = Config.MapSites.sites.tower
			local f = H.rooms.lobby.fixed
			check(
				flat(f.x, f.z, tower.x, tower.z) <= 32 and f.fz == -1,
				"the lobby's door is on Crane Tower's front"
			)
			for _, seed in { 202647, 7, 99001 } do
				local world = WorldMap.build(Config, seed)
				local quest = {}
				for id, st in Config.SideQuests.sites do
					if SideQuestSites.isBuilding(st) or st.square then
						local b = SideQuestSites.place(Config, world, id)
						if b then
							table.insert(quest, { id, b.x, b.z })
						end
					end
				end
				local seen = {}
				for _, id in H.order do
					local st = H.rooms[id]
					local d = HangoutLayout.door(Config, world, id)
					check(d ~= nil, id .. " has a door (seed " .. seed .. ")")
					check(HangoutLayout.known(id), id .. " has a room builder")
					local b = HangoutLayout.building(Config, world, id)
					if not st.fixed then
						check(
							b ~= nil and b.district == nil or (b and b.district == st.district),
							id .. " is in its district"
						)
						if b then
							local cfg = Config.City.districts[st.district]
							check(
								b.x >= cfg.minX and b.x <= cfg.maxX and b.z >= cfg.minZ and b.z <= cfg.maxZ,
								id .. " stands in " .. st.district
							)
							for _, q in quest do
								check(
									flat(b.x, b.z, q[2], q[3]) >= st.away.site,
									id .. " keeps clear of side quest " .. q[1]
								)
							end
							for _, o in seen do
								check(o ~= b, id .. " has its own building")
							end
							table.insert(seen, b)
						end
					end
					if d then
						check(math.abs(d.fx) + math.abs(d.fz) == 1, id .. "'s door faces one way")
						-- the street side is open: no building box on the door's spot
						for _, o in world.buildings do
							local inside = math.abs(d.x - o.x) < o.sx / 2 and math.abs(d.z - o.z) < o.sz / 2
							check(not inside, id .. "'s door is on the street, not in a building")
						end
						-- clear of the Vigil's stairwell and every safehouse pad
						local hd = HqRules.heroDoor(Config, world)
						if hd then
							check(flat(d.x, d.z, hd.x, hd.z) > 20, id .. " is not on the HQ door")
						end
						for _, sh in world.safehouses do
							check(flat(d.x, d.z, sh.x, sh.z) > 12, id .. " is not on a safehouse pad")
						end
					end
				end
			end
		end
	)

	test("Hangouts: the rooms stand sealed above the map, clear of the pockets and the HQ cells", function()
		local P = Config.Story.pockets
		for i, id in H.order do
			local cx, cy, cz = HangoutLayout.centre(Config, id)
			local s = H.rooms[id].size
			check(
				cy > Config.Move.ceiling.hard + Config.Move.ceiling.band + 100,
				id .. " is over the flight ceiling's band"
			)
			check(PocketLayout.at(Config, cx, cy + 3, cz) == nil, id .. " is in no mission pocket")
			check(math.abs(cy - Config.Hq.cell.y) > 300, id .. " is clear of the HQ cells")
			check(HangoutLayout.at(Config, cx, cy + 3, cz) == id, id .. ": the middle is in the room")
			check(HangoutLayout.at(Config, cx, cy + 3, cz + s[3]) == nil, id .. ": outside is not")
			if i > 1 then
				local px = HangoutLayout.centre(Config, H.order[i - 1])
				check(cx - px >= s[1] + 60, id .. " stands apart from the room before it")
			end
			check(cy > P.y + 300 or cy < P.y - 300, id .. " is not at the pockets' height")
		end
		check(HangoutLayout.at(Config, 0, 10, 0) == nil, "the city is no hangout")
	end)

	test(
		"Hangouts: every room has an entry, an exit, a host, a jukebox, its terminals, seats and lights",
		function()
			for _, id in H.order do
				local st = H.rooms[id]
				local r = HangoutLayout.room(Config, id)
				for _, name in { "entry", "exit", "host", "jukebox" } do
					local p = r.spots[name]
					check(
						p ~= nil and HangoutLayout.at(Config, p[1], p[2], p[3]) == id,
						id .. " " .. name .. " is inside"
					)
				end
				for _, name in st.terminals do
					check(r.spots[name] ~= nil, id .. " has its " .. name .. " terminal")
					check(H.terminals[name] ~= nil, name .. " is a known terminal")
				end
				local seats, signs = 0, 0
				for _, b in r.boxes do
					if b.seat then
						seats += 1
					end
					if b.sign then
						signs += 1
					end
					check(type(b.color) == "table" and #b.color == 3, id .. " " .. b.kind .. " has a colour")
					check(
						HangoutLayout.at(Config, b.cx, b.cy, b.cz) == id,
						id .. " " .. b.kind .. " is in its room"
					)
				end
				check(seats >= 6, id .. " has seats (" .. seats .. ")")
				check(signs >= 2, id .. " has signs")
				check(#r.lights >= 3, id .. " is lit")
				check(#r.boxes <= 260, id .. " stays light on parts (" .. #r.boxes .. ")")
				for _, p in r.props do
					check(
						Config.City.kit.props[p.name] ~= nil,
						id .. " prop " .. p.name .. " is a city kit prop"
					)
				end
				-- the host wears catalog looks (the hard rule: faces and hair from the catalog)
				local pick = PeopleLooks.castPick(Config, st.host.cast)
				check(pick ~= nil and pick.face ~= nil, st.host.name .. " has a catalog face")
				check(
					pick ~= nil and (pick.hair ~= nil or pick.bald),
					st.host.name .. " has catalog hair or none"
				)
			end
		end
	)

	test("Hangouts: the jukebox plays real loops, and the music follows it indoors", function()
		for _, t in H.jukebox.tracks do
			check(
				Config.Audio.music[t[1]] ~= nil and not Config.Audio.music[t[1]].sting,
				t[1] .. " is a loop"
			)
		end
		check(MusicPlan.pick(Config, { hangout = "patrolNight" }) == "patrolNight", "the room's track plays")
		check(MusicPlan.pick(Config, { hangout = "nope" }) ~= "nope", "an unknown track is ignored")
		check(MusicPlan.pick(Config, { hangout = "hq", boss = true }) == "boss", "a boss still wins")
	end)

	test("Hangouts: the server wires doors, sides, the fight check, exits and the device's pieces", function()
		local svc = fs.readFile("src/server/Services/HangoutService.luau")
		for _, s in
			{
				"FlagService.inPvpCombat(hero)",
				"st.side and hero.side ~= st.side",
				'hero.scene = "hangout"',
				'player:SetAttribute("Hangout", id)',
				"ContractService.openAt(player, part.Position)",
				'CollectionService:AddTag(rig.model, "NpcGesture")',
				"NpcRig.wearCast(rig, PeopleLooks.castPick(Config, h.cast))",
				'Instance.new("Seat")',
				"PLACEHOLDER ART",
			}
		do
			check(string.find(svc, s, 1, true) ~= nil, "HangoutService: " .. s)
		end
		local init = fs.readFile("src/server/init.server.luau")
		check(
			string.find(init, 'boot("HangoutService", HangoutService.init)', 1, true) ~= nil,
			"the server boots it"
		)
		local client = fs.readFile("src/client/init.client.luau")
		check(string.find(client, "HangoutClient.init()", 1, true) ~= nil, "the device starts it")
		check(
			string.find(client, "hangout = HangoutClient.track()", 1, true) ~= nil,
			"the music knows the room"
		)
		local wx = fs.readFile("src/client/Fx/WeatherFx.luau")
		check(string.find(wx, 'GetAttribute("Hangout")', 1, true) ~= nil, "no weather indoors")
		local toasts = fs.readFile("src/client/Ui/Toasts.luau")
		check(string.find(toasts, 'id == "hangout"', 1, true) ~= nil, "the hangout toasts")
		local map = fs.readFile("src/client/Ui/MapScreen.luau")
		check(string.find(map, '"door_" .. id', 1, true) ~= nil, "the map marks the doors")
	end)
end
