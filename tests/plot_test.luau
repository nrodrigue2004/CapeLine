-- The weekly villain plot (Everything Left 487, own file): Config.Plots, Shared.PlotRules and the server's
-- PlotService. ONLY="Villain plot" runs just these. Called from tests/run.luau.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local PlotRules = require("../src/shared/PlotRules")
	local PassRules = require("../src/shared/PassRules")
	local P = Config.Plots

	test(
		"Villain plot: 8 weekly plots, real incidents of the right side, real events, fixed words",
		function()
			check(P.on and #P.plots == 8, "8 plots")
			local ids = {}
			local T2 = Config.Incidents.templates
			for _, p in P.plots do
				check(not ids[p.id], "one id each: " .. p.id)
				ids[p.id] = true
				check(#p.name > 0 and #p.villainText > 0 and #p.heroText > 0, p.id .. ": its words")
				check(Config.Events.events[p.event] ~= nil, p.id .. ": a real event " .. p.event)
				check(
					table.find(Config.Events.order, p.event) ~= nil,
					p.id .. ": an event EventService can start"
				)
				for side, list in { villain = p.villain, hero = p.hero } do
					check(#list >= 2, p.id .. ": " .. side .. " jobs")
					for _, tid in list do
						local t = T2[tid]
						check(t ~= nil, p.id .. ": a real incident " .. tid)
						if t then
							check(
								t.side == side or t.side == "both",
								p.id .. ": " .. tid .. " is a " .. side .. " incident"
							)
						end
					end
				end
			end
			-- each week has its plot, in turn
			local monday = (Config.Pass.startWeek * 7 - 3) * 86400
			local seen = {}
			for i = 0, 7 do
				local p = PlotRules.plot(P, PassRules.week(monday + i * 7 * 86400 + 3600))
				check(not seen[p.id], "week " .. i .. " has a new plot")
				seen[p.id] = true
			end
		end
	)

	test("Villain plot: points, the meter, marks, the ends and who is paid", function()
		local plot = P.plots[1]
		check(PlotRules.points(P, plot, "villain", "contract") == P.points.contract, "a contract")
		check(PlotRules.points(P, plot, "hero", "rescue", 3) == P.points.rescue * 3, "rescues add up")
		check(PlotRules.points(P, plot, "hero", "kill:Diver") == 0, "kinds count only bare")
		check(PlotRules.points(P, plot, "villain", "find") == 0, "finds do not count")
		local own = plot.villain[1]
		check(
			PlotRules.points(P, plot, "villain", "incident")
					+ PlotRules.points(P, plot, "villain", "incident:" .. own)
				== P.points.incident * P.focus,
			"the plot's own incident counts focus times (the bare key and the template's)"
		)
		check(
			PlotRules.points(P, plot, "hero", "incident:" .. own) == 0,
			"a villain job adds nothing for heroes"
		)
		local r = PlotRules.newRound()
		local meter, done, crossed = PlotRules.add(P, r, "v1", "villain", 30)
		check(meter == 30 and done == nil and #crossed == 1 and crossed[1] == 0.25, "30: past a quarter")
		meter, done, crossed = PlotRules.add(P, r, "h1", "hero", 10)
		check(meter == 20 and #crossed == 0, "heroes push it back")
		meter, done = PlotRules.add(P, r, "v2", "villain", 500)
		check(meter == P.goal and done == "villain", "pulled off at the goal")
		local paid = PlotRules.paid(r, "villain")
		check(
			#paid == 2 and table.find(paid, "v1") and table.find(paid, "v2"),
			"both villains who pushed are paid"
		)
		check(#PlotRules.paid(r, "hero") == 1, "one hero pushed")
		local r2 = PlotRules.newRound()
		local _, d2 = PlotRules.add(P, r2, "h", "hero", P.goal)
		check(d2 == "hero", "foiled at -goal")
		check(PlotRules.add(P, r2, "x", "nobody", 5) == -P.goal, "no side, no points")
		check(PlotRules.share(P, -50, "hero") == 0.5, "a hero's view of the meter")
	end)

	test(
		"Villain plot: the server counts the episode's keys, pays the pushers and shows the state",
		function()
			local svc = fs.readFile("src/server/Services/PlotService.luau")
			for _, s in
				{
					"PlotRules.points(P, plot, side, key, n)",
					"EconomyService.addRenown(player, P.pay.renown)",
					"FameService.add(player, P.pay.fame)",
					"EventService.force(n)",
					'Workspace:SetAttribute("PlotMeter", round.meter)',
					"PassRules.week(os.time())",
				}
			do
				check(string.find(svc, s, 1, true) ~= nil, "PlotService: " .. s)
			end
			check(Config.Pvp.fame[P.pay.fame] ~= nil, "pays Fame like a " .. P.pay.fame)
			local pass = fs.readFile("src/server/Services/PassService.luau")
			check(
				string.find(pass, "PlotService.count(player, key, n)", 1, true) ~= nil,
				"the episode's keys feed it"
			)
			local init = fs.readFile("src/server/init.server.luau")
			check(
				string.find(init, 'boot("PlotService", PlotService.init)', 1, true) ~= nil,
				"the server boots it"
			)
			local hud = fs.readFile("src/client/Ui/PassHud.luau")
			check(string.find(hud, 'GetAttribute("PlotMeter")', 1, true) ~= nil, "the Episode tab shows it")
			local toasts = fs.readFile("src/client/Ui/Toasts.luau")
			check(string.find(toasts, 'id == "plot"', 1, true) ~= nil, "the plot's toasts")
		end
	)
end
