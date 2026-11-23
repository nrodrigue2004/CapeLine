-- The week's own op (missions lane sweep 2026-11-22, Everything Left 341: "a new mission or task force step each
-- week"; episode step 4 reused existing missions). What this proves headless: every episode carries its own
-- short mission in its theme, built only from step kinds and pockets that already run (so it plays like the
-- task force legs), its boss fights use the Act 2 boss scripts' telegraphs and openings, its numbers do not clash
-- with other runs, its 4th step counts a clear of it, and the Episode tab can start it. ONLY="Episode op" runs these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local PassRules = require("../src/shared/PassRules")
	local PocketLayout = require("../src/shared/PocketLayout")

	local E = Config.Episodes
	local KINDS =
		{ hold = true, ["break"] = true, reach = true, chase = true, defeat = true, boss = true, twin = true }

	test("Episode op: every episode has its own op, in a pocket that runs", function()
		local names = {}
		for s, list in E.seasons do
			for e, ep in list do
				local tag = string.format("season %d episode %d", s, e)
				local op = ep.op
				check(op ~= nil and type(op.name) == "string" and op.name ~= "", tag .. " has an op")
				if op then
					check(names[op.name] == nil, tag .. ": its op is its own (" .. op.name .. ")")
					names[op.name] = true
					local okBuild, l = pcall(PocketLayout.build, Config, 1, op.layout)
					check(okBuild, tag .. ": its pocket builds (" .. tostring(op.layout) .. ")")
					check(#op.steps >= 2, tag .. ": at least two steps")
					local fights = 0
					for _, st in op.steps do
						check(
							KINDS[st.kind] == true,
							tag .. ": a step kind that already runs (" .. st.kind .. ")"
						)
						check(type(st.text) == "string" and st.text ~= "", tag .. ": every step has its line")
						if okBuild then
							if st.at then
								check(l.points[st.at] ~= nil, tag .. ": the step's spot is in the pocket")
							end
							if st.kind == "boss" or st.kind == "twin" then
								check(l.points.boss ~= nil, tag .. ": the boss spot is in the pocket")
							end
						end
						if st.kind == "boss" then
							check(Config.Enemies[st.enemy] ~= nil, tag .. ": a real robot boss")
							check(
								st.script == nil or Config.Story.bossScripts[st.script] ~= nil,
								tag .. ": a real boss script (telegraphs and openings)"
							)
							check(st.hpMult <= 5, tag .. ": no sponge boss")
						end
						if st.kind ~= "reach" then
							fights += 1
						end
						for _, sq in st.squads or {} do
							check(
								Config.Enemies[sq[1]] ~= nil and sq[2] > 0,
								tag .. ": real robots in its squads"
							)
						end
					end
					check(fights >= 1, tag .. ": something to do besides walking")
					for _, w in op.waves or {} do
						check(Config.Enemies[w[1]] ~= nil and w[2] > 0, tag .. ": real robots in its waves")
					end
					local last = ep.steps[#ep.steps]
					check(last.key == "op" and last.n == 1, tag .. ": the 4th step is this week's op")
					check(string.find(last.text, op.name, 1, true) ~= nil, tag .. ": the step names the op")
				end
			end
		end
	end)

	test("Episode op: a mission run of its own, counted once", function()
		local list = E.seasons[1]
		local m = PassRules.opMission(Config, list[3], 3, 2)
		check(m ~= nil and m.custom == true and m.op == 3, "a custom run that knows it is an op")
		check(m.num == E.opNum + 3, "numbered after the side quests")
		check(m.minLevel == E.opFloor, "never below the op floor")
		check(PassRules.opMission(Config, list[3], 3, 20).minLevel == 20, "robots at the leader's level")
		check(PassRules.opMission(Config, { steps = {} }, 1, 10) == nil, "no op, no run")
		local taken = { Config.TaskForce.numBase, Config.Nemesis.showdown.num, Config.SideQuests.pocketNum }
		for _, n in taken do
			check(n < E.opNum + 1 or n > E.opNum + #list, "its numbers clash with no other run")
		end
		check(#Config.Story.missions < E.opNum, "or a story mission")
		local pe = { week = 1, steps = 0, counts = { 0, 0, 0, 0 }, intro = 0 }
		local done = PassRules.bump(list[1], pe, "op", 1)
		check(#done == 1 and done[1] == 4 and PassRules.stepDone(pe, 4), "a clear finishes the 4th step")
		check(#PassRules.bump(list[1], pe, "op", 1) == 0, "once")
	end)

	test("Episode op: the Episode tab starts it and the tracker names it", function()
		local pass = fs.readFile("src/server/Services/PassService.luau")
		check(string.find(pass, 'Net.on("EpisodeOp", playOp)', 1, true) ~= nil, "the server starts it")
		check(
			string.find(pass, "MissionService.enterCustom(players, m)", 1, true) ~= nil,
			"through the pockets"
		)
		check(string.find(pass, 'PassService.count(player, "op")', 1, true) ~= nil, "a clear counts the step")
		check(string.find(pass, "hero.level < E.opFloor", 1, true) ~= nil, "the level floor")
		local ms = fs.readFile("src/server/Services/MissionService.luau")
		check(string.find(ms, "op = run.m.op }", 1, true) ~= nil, "a clear says it was the op")
		local rem = fs.readFile("src/shared/Remotes.luau")
		check(string.find(rem, 'EpisodeOp = { dir = "C2S"', 1, true) ~= nil, "a rate-limited remote")
		local hud = fs.readFile("src/client/Ui/PassHud.luau")
		check(string.find(hud, "PLAY THIS WEEK'S OP", 1, true) ~= nil, "the button")
		local story = fs.readFile("src/client/Ui/StoryHud.luau")
		check(string.find(story, "THIS WEEK'S OP: ", 1, true) ~= nil, "the tracker's title")
	end)
end
