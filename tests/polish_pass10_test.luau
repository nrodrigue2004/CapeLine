-- The tenth polish pass (2026-11-24; nate: "choices don't matter"): every story choice (Acts 1 to 3, both sides,
-- both options) pays off later where the player hears and plays it, not only in the next mission's opening camera
-- beat (a beat a returning hero SKIPs): Patch, Lodestar, the Chairman and Vanta name the pick on the radio mid-fight
-- in a mission two or more later, Lodestar (and Patch at his memorial) brings picks up in the Safehouse, Vanta's
-- terms remember the Syndicate's first deal, The Archive plays differently by The Line's pick, and the Journal's
-- YOUR CHOICES list and the result card carry every new payoff. The list is notes/Polish Pass.md ("Tenth pass").
-- Called from tests/run.luau:
--   require("./polish_pass10_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 10" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local StoryPlan = require("../src/shared/StoryPlan")
	local GuidePlan = require("../src/shared/GuidePlan")
	local CinemaPlan = require("../src/shared/CinemaPlan")
	local S = Config.Story

	local function has(path: string, needle: string): boolean
		return string.find(fs.readFile(path), needle, 1, true) ~= nil
	end
	local function byId(id: string): (number, any)
		for n, m in S.missions do
			if m.id == id then
				return n, m
			end
		end
		error("no mission " .. id)
	end
	-- picks with slot n set to option (every other slot 0: no pick)
	local function only(n: number, option: number): { number }
		local out = {}
		for i in S.choices do
			out[i] = 0
		end
		out[n] = option
		return out
	end
	-- every step a side may play in mission num (its list and its branches)
	local function allSteps(num: number, key: string): { any }
		local m = S.missions[num]
		local out = table.clone(m[key] or {})
		for _, b in (m.branches and m.branches[key]) or {} do
			table.insert(out, b)
		end
		return out
	end
	-- Where a choice's option is read, mission by mission: { [mission] = true } (a `when` line in any of a step's
	-- lists, or a branch step on that choice), plus "ending" and "safehouse" (Lodestar or the memorial)
	local function readsOf(c: number, key: string, o: number): { [any]: boolean }
		local out = {}
		local function scan(list: any, where: any)
			for _, l in (type(list) == "table" and list) or {} do
				local w = type(l) == "table" and l.when
				if w and w[1] == c and w[2] == o and (l.side == nil or l.side == key) then
					out[where] = true
				end
			end
		end
		for num, m in S.missions do
			if not m.hero then
				continue
			end
			for _, st in allSteps(num, key) do
				if st.kind == "branch" and st.choice == c then
					out[num] = true
				end
				for _, f in { "lines", "radio", "say" } do
					scan(st[f], num)
				end
			end
		end
		for _, e in S.ending do
			scan(e.lines, "ending")
		end
		if key == "hero" then
			scan(S.guides.lodestar.remember, "safehouse")
			scan(S.guides.lodestar.gone.remember, "safehouse")
		end
		return out
	end

	test("Polish pass 10 #1: every choice id is read somewhere after it is made", function()
		for n, c in S.choices do
			for _, key in { "hero", "villain" } do
				for o in c[key] or {} do
					local reads = readsOf(n, key, o)
					local after = 0
					for where in reads do
						if
							where == "ending"
							or where == "safehouse"
							or (type(where) == "number" and where > c.mission)
						then
							after += 1
						end
					end
					check(
						after >= 1,
						string.format("choice %d %s %d is read after mission %d", n, key, o, c.mission)
					)
				end
			end
		end
	end)

	test(
		"Polish pass 10 #2: choices 1 to 16 pay off in two or more later missions, not only the next opening",
		function()
			for n, c in S.choices do
				if n > 16 then
					continue
				end
				for _, key in { "hero", "villain" } do
					for o in c[key] do
						local reads = readsOf(n, key, o)
						local later = 0
						local far = false
						for where in reads do
							if type(where) == "number" and where > c.mission then
								later += 1
								if where >= c.mission + 2 then
									far = true
								end
							end
						end
						check(
							later >= 2 or far,
							string.format("choice %d %s %d: %d later missions read it", n, key, o, later)
						)
					end
				end
			end
		end
	)

	test("Polish pass 10 #3: a stage's radio lines read `side` and `when` by your own picks", function()
		local _, wanted = byId("MostWanted")
		local carry
		for _, st in wanted.hero do
			if st.kind == "carry" then
				carry = st
			end
		end
		local function texts(side: string, picks: { number }?): string
			local out = {}
			for _, l in GuidePlan.stageLines(carry, side, picks) do
				table.insert(out, l.text)
			end
			return table.concat(out, "\n")
		end
		local kid, crew = texts("hero", only(4, 1)), texts("hero", only(4, 2))
		check(string.find(kid, "pulled clear", 1, true) ~= nil, "the kid you pulled clear")
		check(string.find(kid, "news crew", 1, true) == nil, "not the crew's line")
		check(string.find(crew, "news crew", 1, true) ~= nil, "the crew you caught")
		local none = texts("hero", nil)
		check(string.find(none, "Ceremony", 1, true) == nil, "no picks: no `when` line")
		check(string.find(none, "Hunters are closing in", 1, true) ~= nil, "the plain line still plays")
		-- a shared step's villain-only line never reaches the Vigil
		local _, line = byId("TheLine")
		local sky
		for _, st in line.hero do
			if st.kind == "fake" then
				sky = st
			end
		end
		for _, l in GuidePlan.stageLines(sky, "hero", only(3, 1)) do
			check(string.find(l.text, "Echo Drone", 1, true) == nil, "the Echo Drone line is the Syndicate's")
		end
		local found = false
		for _, l in GuidePlan.stageLines(sky, "villain", only(3, 1)) do
			found = found or string.find(l.text, "Echo Drone", 1, true) ~= nil
		end
		check(found, "the Syndicate's Echo Drone buzzes at Skylance")
		check(
			has(
				"src/client/Controllers/GuideClient.luau",
				'GuidePlan.stageLines(st, m.side or "hero", j and j.choices or {})'
			),
			"the device passes its picks"
		)
		check(
			has("src/client/Controllers/GuideClient.luau", "StoryPlan.lineFor(line, key, picks)"),
			"talk lines read `when` too"
		)
	end)

	test("Polish pass 10 #4: radio payoffs count as played for the Journal and the validator", function()
		check(
			#StoryPlan.validate(Config) == 0,
			"StoryPlan.validate: " .. table.concat(StoryPlan.validate(Config), "; ")
		)
		check(#StoryPlan.validateConsequences(Config) == 0, "the consequences validate")
		check(
			#GuidePlan.validate(Config) == 0,
			"GuidePlan.validate: " .. table.concat(GuidePlan.validate(Config), "; ")
		)
		local n = byId("MostWanted")
		check(
			StoryPlan.payoff(Config, 4, "hero", 1, { mission = n, text = "x" }) == "line",
			"a radio line is a payoff"
		)
		check(StoryPlan.payoff(Config, 4, "hero", 1, { mission = 3, text = "x" }) == nil, "none in Framed")
	end)

	test(
		"Polish pass 10 #5: every new line fits the phone (120) and every Journal payoff the card (80)",
		function()
			for n, c in S.choices do
				for _, key in { "hero", "villain" } do
					for o, opt in c[key] or {} do
						for _, e in opt.later or {} do
							check(#e.text <= 80, string.format("choice %d %s %d later %q", n, key, o, e.text))
						end
					end
				end
			end
			for num, m in S.missions do
				if not m.hero then
					continue
				end
				for _, key in { "hero", "villain" } do
					for _, st in allSteps(num, key) do
						for _, f in { "radio", "lines" } do
							for _, l in (type(st[f]) == "table" and st[f]) or {} do
								if l.when then
									check(
										type(l.text) == "string" and #l.text <= 120,
										"a `when` line of 120 or less"
									)
									check(
										l.side == "hero" or l.side == "villain",
										"a `when` radio line names its side"
									)
									local cc = S.choices[l.when[1]]
									check(cc and cc[l.side] and cc[l.side][l.when[2]] ~= nil, "a real option")
									check(
										GuidePlan.speaker(Config, l.who) ~= nil,
										"a real speaker: " .. tostring(l.who)
									)
								end
							end
						end
						if st.kind ~= "choice" and st.kind ~= "branch" and st.kind ~= "scene" and st.text then
							check(#StoryPlan.text(st, key) <= 40, "tracker line " .. StoryPlan.text(st, key))
						end
					end
				end
			end
			for _, list in { S.guides.lodestar.remember, S.guides.lodestar.gone.remember } do
				for _, r in list do
					check(#r.text <= 120, "remember line " .. r.text)
					local cc = S.choices[r.when[1]]
					check(cc and cc.hero[r.when[2]] ~= nil, "a real Vigil option")
					check(r.from > cc.mission, "remembered after its own mission")
				end
			end
		end
	)

	test("Polish pass 10 #6: Lodestar remembers your picks every second talk, the newest first", function()
		local story = { missions = 0, choices = only(4, 1), pinned = 0, perks = 0 }
		story.missions = StoryPlan.setBit(StoryPlan.setBit(story.missions, 1), 2) -- next up: Framed (3)
		local first = GuidePlan.talk(Config, story, "hero", 1)
		local second = GuidePlan.talk(Config, story, "hero", 2)
		check(
			first and first.who == "lodestar" and not string.find(first.text, "kid", 1, true),
			"talk 1 is the rotation"
		)
		check(
			second and string.find(second.text, "kid you pulled clear", 1, true) ~= nil,
			"talk 2 remembers the kid"
		)
		story.choices = only(4, 2)
		check(
			string.find(GuidePlan.talk(Config, story, "hero", 2).text, "news crew", 1, true) ~= nil,
			"or the crew"
		)
		story.choices = only(4, 0)
		local plain = GuidePlan.talk(Config, story, "hero", 2)
		check(plain and not string.find(plain.text, "Ceremony", 1, true), "no pick: the rotation")
		-- the newest pick first
		story.choices = only(4, 1)
		story.choices[5] = 1
		for k = 1, 4 do
			story.missions = StoryPlan.setBit(story.missions, k)
		end -- next up: The Signal (5)
		check(
			string.find(GuidePlan.talk(Config, story, "hero", 2).text, "real name", 1, true) ~= nil,
			"newest first"
		)
		check(
			string.find(GuidePlan.talk(Config, story, "hero", 4).text, "kid", 1, true) ~= nil,
			"then the older"
		)
		check(GuidePlan.talk(Config, story, "villain", 2) == nil, "no Lodestar for the Syndicate")
		-- at the memorial Patch remembers the star
		for k = 1, 17 do
			story.missions = StoryPlan.setBit(story.missions, k)
		end
		story.choices = only(17, 2)
		local g = GuidePlan.talk(Config, story, "hero", 2)
		check(
			g and g.who == "patch" and string.find(g.text, "left his star", 1, true) ~= nil,
			"Patch on the star"
		)
	end)

	test("Polish pass 10 #7: The Archive plays differently by The Line's pick (both sides)", function()
		local n, m = byId("TheArchive")
		local function kinds(key: string, o: number): string
			local out = {}
			for _, st in StoryPlan.steps(Config, n, key, only(8, o)) do
				table.insert(out, st.kind .. ":" .. StoryPlan.text(st, key))
			end
			return table.concat(out, "\n")
		end
		check(string.find(kinds("hero", 1), "scrap bots", 1, true) ~= nil, "the line blown: scrap bots")
		check(string.find(kinds("hero", 2), "scrap bots", 1, true) == nil, "the line tracked: none")
		check(string.find(kinds("villain", 2), "nobody warned", 1, true) ~= nil, "the core sold: guards")
		check(string.find(kinds("villain", 1), "nobody warned", 1, true) == nil, "the core handed over: none")
		check(#m.hero == #m.villain, "both lists the same length")
		check(StoryPlan.payoff(Config, 8, "hero", 1, { mission = n, text = "x" }) ~= nil, "a real payoff")
		for _, st in m.branches.hero do
			if st.kind == "defeat" then
				check(st.dmg <= 0.5, "under the story's hit share")
			end
		end
	end)

	test("Polish pass 10 #8: camera beats keep their seen bits", function()
		for num, m in S.missions do
			if not m.hero then
				continue
			end
			local k = 0
			for i, st in m.hero do
				if st.kind == "scene" then
					k += 1
					check(
						CinemaPlan.sceneBit(Config, num, i) == CinemaPlan.missionBit(Config, num, k),
						"bit in order"
					)
					check(
						StoryPlan.shared(Config, num, i) or m.villain[i].kind == "scene",
						"the villain's beat beside it"
					)
				end
			end
		end
		-- The Archive's beats are where they were (4 beats, both sides on the same stages)
		local n, m = byId("TheArchive")
		local beats = 0
		for i, st in m.hero do
			if st.kind == "scene" then
				beats += 1
				check(StoryPlan.shared(Config, n, i), "a shared beat")
			end
		end
		check(beats == 4, "The Archive keeps 4 beats: " .. beats)
	end)

	test(
		"Polish pass 10 #9: talks wait for one `when` line per choice and never for the other side's",
		function()
			check(
				has("src/server/Services/MissionService.luau", "picks[c] = math.max(picks[c] or 0, d)"),
				"one per choice"
			)
			check(
				has("src/server/Services/MissionService.luau", "(l.side == nil or l.side == side)"),
				"own side only"
			)
			local _, truce = byId("UneasyTruce")
			local talk
			for _, st in truce.villain do
				if st.kind == "talk" and st.at == "vantaAt" then
					talk = st
				end
			end
			local seen = {}
			for _, l in talk.lines do
				if l.when then
					seen[l.when[2]] = StoryPlan.lineFor(l, "villain", only(5, l.when[2]))
						and not StoryPlan.lineFor(l, "villain", only(5, 3 - l.when[2]))
				end
			end
			check(seen[1] and seen[2], "Vanta remembers the deal or the cut, one each")
		end
	)

	test("Polish pass 10 #10: the Journal and the result card carry the new payoffs", function()
		local story = { missions = 0, choices = {}, pinned = 0, perks = 0 }
		for i in S.choices do
			story.choices[i] = 1
		end
		for k = 1, #S.missions do
			story.missions = StoryPlan.setBit(story.missions, k)
		end
		for act = 1, 3 do
			for _, row in StoryPlan.choiceLog(Config, story, "hero", act) do
				if row.choice <= 16 then
					check(
						#row.later >= 2,
						string.format("choice %d shows %d payoffs", row.choice, #row.later)
					)
				end
				check(row.more == 0, "every payoff in view once the story is done")
			end
		end
		local n = byId("GuardianProtocol")
		local got = StoryPlan.remembered(Config, story, "hero", n)
		check(#got >= 3, "Guardian Protocol's card remembers three picks: " .. #got)
	end)
end
