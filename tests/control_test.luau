-- Map control (Everything Left 490, 2026-11-23; Config.Control, Shared.ControlRules, ControlService, Fx.ControlFx,
-- FlagService's zone rings). ONLY="Control" runs these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local ControlRules = require("../src/shared/ControlRules")
	local WorldMap = require("../src/shared/WorldMap")
	local Rng = require("../src/shared/Rng")
	local IncidentSpots = require("../src/shared/IncidentSpots")
	local SideQuestSites = require("../src/shared/SideQuestSites")
	local MapSites = require("../src/shared/MapSites")
	local C = Config.Control

	test("Control: one big point a region, clear of quests, safe places and each other", function()
		-- nate 2026-11-23 17:02Z "i want less pvp zones" / "just larger" / "and not in the way of other stuffl ike
		-- quests"
		check(#C.regions >= 4, "four regions or more")
		local pts = ControlRules.points(Config)
		check(#pts <= 6, "few zones (" .. #pts .. ")")
		for _, r in C.regions do
			check(#r.points == 1, r.id .. ": one point a region")
		end
		check(C.radius >= 140, "rings big (nate: just larger)")
		local world = WorldMap.build(Config, 1)
		-- every place a quest happens on the map: side quest sites (their doors or squares) and story missions'
		-- map points
		local quests = {}
		for id in Config.SideQuests.sites do
			local ok, x, z = pcall(SideQuestSites.spot, Config, world, id)
			if ok and x then
				table.insert(quests, { name = "side quest site " .. id, x = x, z = z })
			end
		end
		for name in Config.MapSites.sites do
			local l = MapSites.on(Config, name) and MapSites.layout(Config, world, name)
			if l then
				for k, p in l.points do
					if type(p[1]) == "number" then
						table.insert(quests, { name = "mission " .. name .. "." .. k, x = p[1], z = p[3] })
					end
				end
			end
		end
		check(#quests > 40, "quest spots found (" .. #quests .. ")")
		local settled = {}
		for _, p in pts do
			local rng = Rng.new(Rng.hash(p.id, 490))
			local x, _, z = IncidentSpots.groundNear(Config, world, p.x, p.z, C.settle, rng)
			settled[p.id] = { x = x, z = z }
			for id, s in world.safehouses do
				local d = math.sqrt((s.x - x) ^ 2 + (s.z - z) ^ 2)
				check(
					d > Config.World.safehouse.safeRadius + C.radius + 20,
					p.name .. ": clear of safehouse " .. id
				)
			end
			for id, b in world.beacons do
				local d = math.sqrt((b.x - x) ^ 2 + (b.z - z) ^ 2)
				check(d > C.radius + 30, p.name .. ": clear of beacon " .. tostring(id))
			end
			for _, q in quests do
				local d = math.sqrt((q.x - x) ^ 2 + (q.z - z) ^ 2)
				check(
					d > C.radius + C.questClear,
					p.name .. ": clear of " .. q.name .. " (" .. math.floor(d) .. ")"
				)
			end
		end
		for a = 1, #pts do
			for b = a + 1, #pts do
				local d = math.sqrt((settled[a].x - settled[b].x) ^ 2 + (settled[a].z - settled[b].z) ^ 2)
				check(
					d >= 900,
					pts[a].name .. " and " .. pts[b].name .. " far apart (" .. math.floor(d) .. ")"
				)
			end
		end
		-- spread over the map (nate earlier: "3 right next to each other but then nothing near them"): one in each
		-- corner round the hub
		local q = {}
		for a = 1, #pts do
			local x, z = settled[a].x, settled[a].z
			q[(if x < 0 then "w" else "e") .. (if z < 0 then "n" else "s")] = true
		end
		check(q.wn and q.en and q.ws and q.es, "a point in each corner of the map")
	end)
	test("Control: one side takes, both sides hold it, nobody lets it settle", function()
		local p = ControlRules.points(Config)[1]
		local what, side = nil, nil
		local t = 0
		while not what and t < 200 do
			what, side = ControlRules.step(Config, p, 1, 0, 0.25)
			t += 0.25
		end
		check(what == "taken" and side == "vigil", "the Vigil takes it")
		check(math.abs(t - C.capture) <= 0.5, "in about `capture` seconds alone")
		local _, _, both = ControlRules.step(Config, p, 1, 2, 1)
		check(both and p.progress == 1, "contested: it holds still")
		-- the Syndicate with 3 takes it back: through nobody to theirs
		local lost, took = false, false
		for _ = 1, 400 do
			local w, s = ControlRules.step(Config, p, 0, 3, 0.25)
			lost = lost or w == "lost"
			if w == "taken" then
				took = s == "syndicate"
				break
			end
		end
		check(lost and took and p.owner == "syndicate", "lost to nobody, then taken")
		-- half way then everyone leaves: it settles back to its holder
		for _ = 1, 20 do
			ControlRules.step(Config, p, 2, 0, 0.25)
		end
		check(p.progress > -1, "pushed")
		for _ = 1, 400 do
			ControlRules.step(Config, p, 0, 0, 0.25)
		end
		check(p.progress == -1 and p.owner == "syndicate", "settles back")
		-- a crowd is faster, capped
		local q = ControlRules.points(Config)[2]
		local n = 0
		repeat
			n += 1
		until ControlRules.step(Config, q, 10, 0, 0.25) == "taken"
		check(n * 0.25 >= C.capture / C.crowdMax - 0.5, "a crowd is capped at crowdMax")
	end)

	test("Control: weeks, holders, the hourly pay cap", function()
		local mon = 1795392000 -- 2026-11-23 00:00 UTC, a Monday
		check(
			ControlRules.week(mon) == ControlRules.week(mon + 6 * 86400 + 86399),
			"one week Monday to Sunday"
		)
		check(ControlRules.week(mon - 1) == ControlRules.week(mon) - 1, "Sunday night is last week")
		check(ControlRules.nextWeek(mon + 10) == mon + 7 * 86400, "next Monday")
		local tally = {}
		ControlRules.addTake(tally, "Docks", "vigil")
		ControlRules.addTake(tally, "Docks", "syndicate")
		check(ControlRules.holder(tally.Docks) == nil, "a tie holds nothing")
		ControlRules.addTake(tally, "Docks", "syndicate")
		check(ControlRules.holder(tally.Docks) == "syndicate", "more takes hold it")
		local into = { Docks = { v = 5, s = 0 } }
		ControlRules.merge(into, tally)
		check(into.Docks.v == 6 and into.Docks.s == 2, "merged")
		local ledger = {}
		for i = 1, C.pay.perHour do
			check(ControlRules.payable(Config, ledger, 1000 + i), "paid " .. i)
			table.insert(ledger, 1000 + i)
		end
		check(not ControlRules.payable(Config, ledger, 1100), "capped this hour")
		check(ControlRules.payable(Config, ledger, 1000 + 3601 + C.pay.perHour), "paid again after an hour")
		check(Config.Pvp.fame.control ~= nil, "a take earns Fame or Infamy")
	end)

	test("Control: wired into the flag, the server and the screen", function()
		local flag = fs.readFile("src/server/Services/FlagService.luau")
		check(string.find(flag, "FlagService.zoneAt", 1, true) ~= nil, "the rings are PvP zones")
		check(
			string.find(flag, 'zone = if zone then "control"', 1, true) ~= nil,
			"the device is told which zone"
		)
		local svc = fs.readFile("src/server/Services/ControlService.luau")
		check(
			string.find(svc, "FlagService.zoneAt = zoneAt", 1, true) ~= nil,
			"ControlService hands over its rings"
		)
		check(string.find(svc, "ControlRules.payable", 1, true) ~= nil, "pay is capped")
		check(
			string.find(fs.readFile("src/server/init.server.luau"), 'boot("ControlService"', 1, true) ~= nil,
			"booted"
		)
		check(
			string.find(fs.readFile("src/client/Ui/Radar.luau"), "ControlClient.points", 1, true) ~= nil,
			"on the radar"
		)
		check(
			string.find(fs.readFile("src/client/Ui/PvpHud.luau"), "Config.Control.text.warn", 1, true) ~= nil,
			"warned"
		)
		check(
			string.find(fs.readFile("src/client/Fx/ControlFx.luau"), "PVP ZONE", 1, true) ~= nil,
			"the sign says PvP"
		)
	end)
end
