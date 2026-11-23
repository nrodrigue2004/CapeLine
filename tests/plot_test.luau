-- Update 2's weekly villain plot (Everything Left 487). What this proves headless: the week's plot is seeded by week
-- (the episodes' weeks), the same everywhere, every plot comes round and none plays twice in a row; it tilts the
-- spawns (its incidents and events weigh more, the episode's weights kept); its points come from the counting keys
-- the game already sends; the stage maths; the save's claim and week roll pay once and never twice; the news lines
-- and the wiring. ONLY="Plot" runs these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local PlotRules = require("../src/shared/PlotRules")
	local PassRules = require("../src/shared/PassRules")
	local IncidentPlan = require("../src/shared/IncidentPlan")
	local NewsPlan = require("../src/shared/NewsPlan")
	local ProfileSchema = require("../src/shared/ProfileSchema")
	local Remotes = require("../src/shared/Remotes")

	local P = Config.Plots

	local function has(path: string, needle: string): boolean
		return string.find(fs.readFile(path), needle, 1, true) ~= nil
	end

	test("Plot: every plot is real data with both sides' goals and lines", function()
		local nums, ids = {}, {}
		for i, p in P.plots do
			local tag = "plot " .. i
			check(not nums[p.num] and not ids[p.id], tag .. ": its own num and id")
			nums[p.num], ids[p.id] = true, true
			check(p.num >= 1 and p.num <= 99, tag .. ": num fits the news number")
			for _, f in { "name", "villain", "headline" } do
				check(type(p[f]) == "string" and p[f] ~= "", tag .. ": " .. f)
			end
			for _, side in { "vigil", "syndicate" } do
				check(type(p[side].goal) == "string" and type(p[side].line) == "string", tag .. ": " .. side)
			end
			check(
				p.vigil.goal ~= p.syndicate.goal and p.vigil.line ~= p.syndicate.line,
				tag .. ": the sides differ"
			)
			check(#p.incidents >= 2, tag .. ": shapes incidents")
			local hero, villain = false, false
			for _, tid in p.incidents do
				local t = Config.Incidents.templates[tid]
				check(t ~= nil, tag .. ": a real incident " .. tid)
				if t then
					hero = hero or t.side ~= "villain"
					villain = villain or t.side ~= "hero"
				end
			end
			check(hero and villain, tag .. ": incidents for both sides")
			for _, id in p.events do
				check(Config.Events.events[id] ~= nil, tag .. ": a real event " .. id)
			end
			for _, kind in p.robots do
				check(Config.Enemies[kind] ~= nil, tag .. ": a real robot " .. kind)
			end
		end
		check(#P.plots >= 4, "enough plots to rotate")
	end)

	test("Plot: seeded by week, same weeks as the episodes, never twice in a row", function()
		local t = 1795000000
		check(PlotRules.week(t) == PassRules.week(t), "the episodes' weeks")
		check(PlotRules.weekEnds(t) == PassRules.weekEnds(t), "the same week end")
		local seen, last = {}, nil
		local start = PlotRules.week(t)
		for w = start, start + #P.plots * 20 do
			local p, i = PlotRules.pick(Config, w)
			check(p ~= nil and P.plots[i] == p, "week " .. w .. " has a plot")
			local again = PlotRules.pick(Config, w)
			check(again == p, "the same plot for the same week (every server)")
			check(p ~= last, "not twice in a row at week " .. w)
			last = p
			seen[i] = (seen[i] or 0) + 1
		end
		for i in P.plots do
			check((seen[i] or 0) >= 15, "plot " .. i .. " comes round")
		end
		-- each run of weeks plays every plot once
		local run = PlotRules.order(Config, 5)
		table.sort(run)
		for i = 1, #P.plots do
			check(run[i] == i, "a run holds each plot once")
		end
	end)

	test("Plot: it tilts the incident and event picks", function()
		local plot = P.plots[1]
		local boost = PlotRules.incidentBoost(Config, plot)
		for _, tid in plot.incidents do
			check(boost[tid] == P.incidentBoost, "boosted " .. tid)
		end
		local w = PlotRules.eventWeights(Config, plot, { [plot.events[1]] = 4, Other = 2 })
		check(w[plot.events[1]] == 4 * P.eventBoost, "multiplies the episode's weight")
		check(w.Other == 2, "the episode's other weights kept")
		check(w[plot.events[2]] == P.eventBoost, "a plot event the episode doesn't name")
		-- an incident pick with the boost picks the boosted template more often
		local IC = Config.Incidents
		local valid =
			{ street = true, tower = true, tram = true, sign = true, roof = true, crane = true, nest = true }
		local function count(b)
			local rng = require("../src/shared/Rng").new(7)
			local n = 0
			for _ = 1, 2000 do
				local tid = IncidentPlan.pick(IC, rng, "hero", valid, nil, false, false, 1, nil, nil, b)
				if tid == "SniperNest" then
					n += 1
				end
			end
			return n
		end
		check(count({ SniperNest = 3 }) > count(nil) * 2, "a boosted template comes up much more")
	end)

	test("Plot: points come from the keys the game already counts", function()
		local plot = P.plots[1]
		local pts = P.points
		check(PlotRules.points(Config, plot, "incident") == pts.incident, "any incident")
		check(
			PlotRules.points(Config, plot, "incident:" .. plot.incidents[1]) == pts.plotIncident,
			"a plot incident"
		)
		check(
			PlotRules.points(Config, plot, "incident:NotAPlotOne") == 0,
			"another template adds nothing more"
		)
		check(PlotRules.points(Config, plot, "event:" .. plot.events[1]) == pts.plotEvent, "a plot event")
		check(PlotRules.points(Config, plot, "kill:" .. plot.robots[1]) == pts.plotRobot, "a plot robot")
		check(PlotRules.points(Config, plot, "kill") == 0, "plain kills score nothing")
		check(PlotRules.points(Config, plot, "contract") == pts.contract, "contracts")
		check(PlotRules.points(Config, plot, "boss") == pts.boss, "world bosses")
		check(PlotRules.points(Config, plot, "mystery") == 0, "unknown keys score nothing")
		check(PlotRules.sideKey("villain") == "s" and PlotRules.sideKey("hero") == "v", "sides")
		check(
			has("src/server/Services/PassService.luau", "PassService.Counted:Fire"),
			"PassService's counts feed it"
		)
		check(has("src/server/Services/PlotService.luau", "EventService.Paid:Connect"), "events feed it")
	end)

	test("Plot: stage maths", function()
		local St = P.stages
		local s, f = PlotRules.stage(Config, 0)
		check(s == 0 and f == 0, "nothing yet")
		s, f = PlotRules.stage(Config, St[1] / 2)
		check(s == 0 and math.abs(f - 0.5) < 1e-6, "half way to stage 1")
		s, f = PlotRules.stage(Config, St[1])
		check(s == 1 and f == 0, "stage 1 reached")
		s, f = PlotRules.stage(Config, (St[1] + St[2]) / 2)
		check(s == 1 and math.abs(f - 0.5) < 1e-6, "half way to stage 2")
		s, f = PlotRules.stage(Config, St[#St] * 10)
		check(s == #St and f == 1, "every stage")
		for i = 2, #St do
			check(St[i] > St[i - 1], "stages climb")
		end
		check(#St <= 9, "a stage fits one news digit")
		local a = PlotRules.packNews(6, 3, 5)
		local n, v, sy = PlotRules.unpackNews(a)
		check(n == 6 and v == 3 and sy == 5, "the news number packs and unpacks")
	end)

	test("Plot: claim pays once, the roll pays leftovers once, no effort no pay", function()
		local pp = PlotRules.fresh(100)
		check(PlotRules.owed(Config, pp).credits == 0, "nothing owed at the start")
		PlotRules.add(pp, "v", P.effortPts - 1)
		PlotRules.see(pp, 2, 3)
		check(PlotRules.owed(Config, pp).credits == 0, "under the effort mark: nothing, even with stages")
		PlotRules.add(pp, "v", 1)
		local o = PlotRules.owed(Config, pp)
		check(o.effort == 1 and o.stages == 2, "effort plus the Vigil's 2 stages (not the Syndicate's)")
		local E, Sg = P.rewards.effort, P.rewards.stage
		check(o.credits == E.credits + 2 * Sg.credits, "the sum")
		local got = PlotRules.claim(Config, pp)
		check(got.credits == o.credits, "claim pays it")
		check(PlotRules.claim(Config, pp).credits == 0, "never twice")
		PlotRules.see(pp, 3, 3)
		check(PlotRules.owed(Config, pp).stages == 1, "a new stage is owed")
		PlotRules.see(pp, 1, 1)
		check(pp.vSeen == 3, "seen stages never drop")
		PlotRules.add(pp, "s", P.effortPts)
		local leftover = PlotRules.roll(Config, pp, 101)
		check(
			leftover ~= nil and leftover.stages == 1 + 3 and leftover.effort == 1,
			"the roll pays leftovers"
		)
		check(pp.week == 101 and pp.v == 0 and pp.s == 0 and pp.got == 0, "a fresh week")
		check(PlotRules.roll(Config, pp, 101) == nil, "same week: nothing")
		local blank = PlotRules.fresh(0)
		check(PlotRules.roll(Config, blank, 5) == nil, "a brand new save owes nothing")
		check(blank.week == 5, "and joins the week")
	end)

	test("Plot: the save has it and repair cleans it", function()
		local d = ProfileSchema.default()
		check(type(d.plot) == "table" and d.plot.week == 0, "a fresh save has it")
		local raw = ProfileSchema.default()
		raw.plot = { week = "x", v = -5, s = 1e12, got = 9, vSeen = 99 }
		local p = ProfileSchema.load(raw)
		check(p.plot.week == 0 and p.plot.v == 0, "bad numbers cleaned")
		check(p.plot.got <= 3 and p.plot.vSeen <= 9 and p.plot.sPaid == 0, "bits and stages in range")
		local old = ProfileSchema.default()
		old.plot = nil
		check(type(ProfileSchema.load(old).plot) == "table", "an old save gets one")
	end)

	test("Plot: news lines, the HUD, the Journal and the wiring", function()
		local plot = P.plots[2]
		local function line(kind, a)
			return NewsPlan.text(Config, { k = NewsPlan.CODE[kind], a = a }, nil)
		end
		check(line("plotStart", plot.num) ~= nil, "the headline")
		check(line("plotVigil", plot.num * 10 + 2) ~= nil, "a Vigil stage")
		check(line("plotSyndicate", plot.num * 10 + 1) ~= nil, "a Syndicate stage")
		check(line("plotNow", PlotRules.packNews(plot.num, 1, 2)) ~= nil, "the bar")
		check(line("plotVigil", plot.num * 10) == nil, "stage 0 is no news")
		check(line("plotStart", 98) == nil, "an unknown plot is no news")
		check(not NewsPlan.named("plotStart"), "plot news names nobody")
		for _, r in { "PlotOpen", "PlotClaim" } do
			check(Remotes[r] and Remotes[r].dir == "C2S" and #Remotes[r].schema == 0, r .. " takes nothing")
		end
		check(Remotes.PlotState and Remotes.PlotState.dir == "S2C", "PlotState")
		check(has("src/server/init.server.luau", 'boot("PlotService"'), "it boots")
		check(has("src/server/Services/PlotService.luau", "UpdateAsync"), "the shared tally")
		check(has("src/server/Services/IncidentService.luau", "IncidentService.boost"), "incidents tilt")
		check(has("src/server/Services/EventService.luau", "EventService.weights("), "events tilt")
		check(has("src/client/Ui/Journal.luau", "PlotHud.drawInto(body)"), "on the Journal's REP tab")
		check(has("src/client/Ui/WorldHud.luau", "PlotHud.row()"), "the tracker row")
		check(has("src/client/Ui/Toasts.luau", '"plotPaid"'), "the pay toast")
	end)
end
