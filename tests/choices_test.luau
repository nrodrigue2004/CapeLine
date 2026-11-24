-- choices pass (nate's playtest 2026-11-23: "the choices dont even matter either"): every story choice in missions
-- 1 to 18, on both sides and for both options, shows a consequence card right after the pick and pays off later in
-- a way that differs between the two options (a later mission's lines, a branch that plays differently, or the act's
-- ending broadcast); the Journal lists each pick with what it caused. Run by tests/run.luau (ONLY=Choices):
--   require("./choices_test")({ test = test, check = check, Config = Config })

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local StoryPlan = require("../src/shared/StoryPlan")
	local GuidePlan = require("../src/shared/GuidePlan")
	local PocketLayout = require("../src/shared/PocketLayout")
	local S = Config.Story

	local function has(text: string, needle: string): boolean
		return string.find(text, needle, 1, true) ~= nil
	end

	-- picks with slot n set to option (every other slot option 1)
	local function picks(n: number, option: number): { number }
		local out = {}
		for i in S.choices do
			out[i] = 1
		end
		out[n] = option
		return out
	end

	-- Everything a side sees and plays in a mission for these picks: each step's kind and goal, and every scene
	-- line it reads
	local function plays(num: number, side: string, choices: { number }): string
		local out = {}
		for _, st in StoryPlan.steps(Config, num, side, choices) do
			table.insert(out, tostring(st.kind) .. ":" .. StoryPlan.text(st, side))
			if st.kind == "scene" then -- (a talk's lines have no times)
				for _, l in StoryPlan.sceneLines(st, side, choices) do
					table.insert(out, l.who .. "=" .. l.text)
				end
			else -- (polish pass 10) a stage's radio and a talk's lines, by the picks too
				for _, l in GuidePlan.stageLines(st, side, choices) do
					table.insert(out, l.who .. "~" .. l.text)
				end
				for _, l in st.lines or {} do
					local t = StoryPlan.lineFor(l, side, choices) and GuidePlan.lineText(l, side)
					if t then
						table.insert(out, l.who .. ":" .. t)
					end
				end
			end
		end
		return table.concat(out, "\n")
	end

	local function broadcast(id: string, side: string, choices: { number }): string
		local out = {}
		for _, l in StoryPlan.endingLines(Config, id, side, choices) do
			table.insert(out, l.who .. "=" .. l.text)
		end
		return table.concat(out, "\n")
	end

	test("Choices: the story data and every line still validate", function()
		local problems = StoryPlan.validate(Config)
		check(#problems == 0, "StoryPlan.validate: " .. table.concat(problems, "; "))
		local guide = GuidePlan.validate(Config)
		check(#guide == 0, "GuidePlan.validate: " .. table.concat(guide, "; "))
		check(#StoryPlan.validateConsequences(Config) == 0, "the consequences validate")
		-- the validator catches a payoff the data does not play
		local opt = S.choices[1].hero[1]
		local keep = opt.later
		opt.later = { { mission = 9, text = "Nothing plays this" } }
		local bad = StoryPlan.validateConsequences(Config)
		opt.later = keep
		check(#bad >= 1, "a payoff with no line or branch behind it is refused")
	end)

	test(
		"Choices: every pick in missions 1-18 has a consequence beat and a later payoff that differs",
		function()
			local missions = {}
			for n, c in S.choices do
				missions[c.mission] = n
			end
			for num = 1, 18 do
				check(missions[num] ~= nil, S.missions[num].name .. " has a choice")
			end
			for n, c in S.choices do
				for _, side in { "hero", "villain" } do
					for o = 1, 2 do
						local where = string.format("choice %d %s %d (%s)", n, side, o, c[side][o].label)
						-- the beat right after the pick
						local cq = StoryPlan.consequence(Config, n, side, o)
						check(cq ~= nil and cq.label == c[side][o].label, where .. ": a consequence card")
						check(cq ~= nil and #cq.result >= 10, where .. ": it says what the pick caused")
						check(cq ~= nil and #cq.gains >= 1, where .. ": and what it paid")
						check(
							cq ~= nil and cq.result ~= StoryPlan.consequence(Config, n, side, 3 - o).result,
							where .. ": each option its own consequence"
						)
						-- the later payoffs: at least one outside the pick's own mission, and each one plays differently
						local outside = 0
						for i, e in c[side][o].later or {} do
							local kind = StoryPlan.payoff(Config, n, side, o, e)
							check(kind ~= nil, string.format("%s later[%d]: the data plays it", where, i))
							local mine, other
							if e.ending then
								mine = broadcast(e.ending, side, picks(n, o))
								other = broadcast(e.ending, side, picks(n, 3 - o))
							else
								mine = plays(e.mission, side, picks(n, o))
								other = plays(e.mission, side, picks(n, 3 - o))
							end
							check(
								mine ~= other,
								string.format("%s later[%d]: differs from the other option", where, i)
							)
							if e.ending or e.mission ~= c.mission then
								outside += 1
								check(
									e.mission >= c.mission,
									string.format("%s later[%d]: comes after the pick", where, i)
								)
							end
						end
						check(outside >= 1, where .. ": pays off after its own mission")
					end
				end
			end
		end
	)

	test("Choices: earlier picks change Live, The Copy and the truce (branches), in their pockets", function()
		local cases = {
			{ num = 4, choice = 1, side = "hero", fight = 2 },
			{ num = 4, choice = 1, side = "villain", fight = 2 },
			{ num = 6, choice = 2, side = "villain", fight = 2 },
			{ num = 14, choice = 13, side = "hero", fight = 2 },
			{ num = 14, choice = 13, side = "villain", fight = 1 },
		}
		for _, k in cases do
			local m = S.missions[k.num]
			local where = string.format("%s %s (choice %d)", m.name, k.side, k.choice)
			local stage = nil
			for i, st in m[k.side] do
				if st.kind == "branch" and st.choice == k.choice then
					stage = i
				end
			end
			check(stage ~= nil, where .. ": a branch on the earlier pick")
			check(
				StoryPlan.pendingBranch(Config, k.num, k.side, stage or 0) == k.choice,
				where .. ": names it"
			)
			local fight = StoryPlan.stage(Config, k.num, stage or 0, k.side, picks(k.choice, k.fight))
			local calm = StoryPlan.stage(Config, k.num, stage or 0, k.side, picks(k.choice, 3 - k.fight))
			check(
				fight ~= nil and fight.kind == "defeat" and fight.dmg <= 0.6,
				where .. ": one pick brings a squad"
			)
			check(calm == nil, where .. ": the other leaves the way clear")
			check(
				StoryPlan.stage(Config, k.num, stage or 0, k.side, {}) == nil,
				where .. ": no pick yet, no step"
			)
			local l = PocketLayout.build(Config, 1, m.layout)
			check(l.points.spawn ~= nil, where .. ": the squad comes in at the pocket's spawn")
			for _, row in (fight and fight.squads) or {} do
				check(Config.Enemies[row[1]] ~= nil, row[1] .. " is a robot")
			end
			check(#m.hero == #m.villain, where .. ": both lists stay one per stage")
		end
	end)

	test("Choices: the Journal lists each pick, what it caused and its payoffs as they come", function()
		local story = { missions = 0, choices = {}, perks = 0 }
		for i in S.choices do
			story.choices[i] = 0
		end
		local log = StoryPlan.choiceLog(Config, story, "hero", 1)
		check(#log == 6, "Act 1's six choices")
		check(log[1].label == nil, "not picked yet")
		local ok = StoryPlan.pick(Config, story, 1, 1, "hero")
		check(ok, "pick Save the Bridge")
		local row
		for _, r in StoryPlan.choiceLog(Config, story, "hero", 1) do
			if r.choice == 1 then
				row = r
			end
		end
		check(
			row and row.label == "Save the Bridge" and row.result == S.choices[1].hero[1].result,
			"pick and result"
		)
		check(row and #row.later == 0 and row.more >= 2, "payoffs wait for their missions")
		StoryPlan.clear(story, 3)
		StoryPlan.clear(story, 4)
		for _, r in StoryPlan.choiceLog(Config, story, "hero", 1) do
			if r.choice == 1 then
				row = r
			end
		end
		check(
			row and #row.later == 2 and row.more == 1, -- (polish pass 10: Live's payoff, still to come)
			"both payoffs shown once Framed and The Copy are cleared"
		)
		-- the mission's result card names what came back
		local back = StoryPlan.remembered(Config, story, "hero", 4)
		check(back[1] == S.choices[1].hero[1].later[2].text, "The Copy's card: the bridge pick came back")
		check(
			#StoryPlan.remembered(Config, story, "hero", 3) == 0,
			"its own mission's branch is not 'remembered'"
		)
		-- the side reads its own options
		local v = { missions = 0, choices = {}, perks = 0 }
		for i in S.choices do
			v.choices[i] = 0
		end
		StoryPlan.pick(Config, v, 6, 2, "villain")
		StoryPlan.clear(v, 6)
		local vrow
		for _, r in StoryPlan.choiceLog(Config, v, "villain", 1) do
			if r.choice == 6 then
				vrow = r
			end
		end
		check(
			vrow and vrow.label == "Sell the Footage" and #vrow.later == 1,
			"the act's ending payoff after Live"
		)
	end)

	test(
		"Choices: the ending broadcasts read the act's last pick, before the card where it must be",
		function()
			local e = S.ending.act1
			for _, side in { "hero", "villain" } do
				for o = 1, 2 do
					local lines = StoryPlan.endingLines(Config, "act1", side, picks(6, o))
					check(
						#lines == 4,
						"act1: Crane's three lines and the one for this pick (" .. side .. " " .. o .. ")"
					)
					for i, l in lines do
						check(l.at < e.enemyAt, "act1: every line before the PUBLIC ENEMY card")
						check(i == 1 or lines[i - 1].at <= l.at, "in time order")
					end
				end
			end
			check(
				#StoryPlan.endingLines(Config, "act1", "hero", {}) == 3,
				"no pick: Crane's three lines only"
			)
			check(
				broadcast("act3", "hero", picks(18, 1)) ~= broadcast("act3", "hero", picks(18, 2)),
				"the Vigil's finale news reads June's message or not"
			)
			check(
				broadcast("act3s", "villain", picks(18, 1)) ~= broadcast("act3s", "villain", picks(18, 2)),
				"the Syndicate's finale news reads the tower's name"
			)
		end
	)

	test("Choices: the card, the Journal and the broadcast are wired, and nothing changes stats", function()
		local hud = fs.readFile("src/client/Ui/StoryHud.luau")
		check(has(hud, 'Popups.show("choiceResult"'), "the consequence card waits in the popup line")
		check(has(hud, "showConsequence(id, option)"), "it shows right after the pick")
		check(has(hud, "StoryPlan.endingLines("), "the broadcast reads the picks")
		check(has(hud, "StoryPlan.remembered("), "the result card names a payoff")
		local card = Config.Ui.popups.cards.choiceResult
		check(
			card and card.urgent == true and card.life <= 10,
			"an urgent card with a short life (over a beat)"
		)
		check(
			has(fs.readFile("src/client/Ui/Journal.luau"), "StoryPlan.choiceLog("),
			"the Journal's YOUR CHOICES"
		)
		local W = S.choiceCard
		check(W.title == "YOUR CHOICES" and W.footer.hero and W.footer.villain, "the card's words in Config")
		local OK = {
			label = true,
			flag = true,
			rep = true,
			reward = true,
			say = true,
			perk = true,
			arena = true,
			result = true,
			later = true,
		}
		for n, c in S.choices do
			for _, side in { "hero", "villain" } do
				for o, opt in c[side] do
					for k in opt do
						check(
							OK[k] == true,
							string.format("choice %d %s %d: %s (looks, words and pay only)", n, side, o, k)
						)
					end
					for k in opt.reward or {} do
						check(k == "title" or k == "credits", "a title or Credits only")
					end
				end
			end
		end
		check(StoryPlan.actSkillPoints(Config) == 8, "Act 1 still grants 8 Skill Points")
		check(S.saveRoom.choices == 24, "no new save room")
	end)
	test("Choices: the news ticker remembers your latest picks (StoryPlan.newsLines)", function()
		local StoryPlan = require("../src/shared/StoryPlan")
		local story = { choices = {}, missions = 0 }
		local n1 = StoryPlan.actChoices(Config, 1)
		check(#n1 >= 2, "act 1 has choices")
		check(#StoryPlan.newsLines(Config, story, "hero", 3, "X: ") == 0, "no picks, no lines")
		story.choices[n1[1]] = 1
		story.choices[n1[2]] = 2
		local lines = StoryPlan.newsLines(Config, story, "hero", 3, "X: ")
		check(#lines == 2, "a line a pick")
		check(string.sub(lines[1], 1, 3) == "X: ", "after the prefix")
		local o2 = StoryPlan.option(Config, n1[2], "hero", 2)
		check(o2 and lines[1] == "X: " .. string.upper(o2.result), "newest first, the pick's result")
		local fs = require("@lune/fs")
		check(
			string.find(fs.readFile("src/client/Ui/NewsHud.luau"), "StoryPlan.newsLines(", 1, true) ~= nil,
			"the screens use it"
		)
	end)
end
