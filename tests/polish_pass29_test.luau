-- The twenty-ninth polish pass (2026-11-26): the story missions and their gates after nate's card "Slow levels 10 to
-- 15 a bit" (Config.Economy.levels.mid x2.2). No new feature, no save change. #0 walks the four typical heroes
-- (story-first and mixed, hero and villain) from the prologue's end to Act 3's end on tests/first30_sim.luau
-- (stopStory) and prints each mission's gate against when they reach it, before > after this pass. The rest: the
-- party's picks and first clears (a lead handed on, a member who was not asked, a friend a level short, a chooser
-- acts behind), the act's ending broadcast, the Nemesis Showdown (its robots' phase, its Heal Drone), task forces as
-- one clear and their weekly double, and every act's missions named as unlocks with the story.
-- The list is notes/Polish Pass.md ("Twenty-ninth pass"); the Studio checks are notes/Tasks.md 2900-2949. Called
-- from tests/run.luau:
--   require("./polish_pass29_test")({ test = test, check = check, Config = Config, place = ..., walker = ... })
-- ONLY="Polish pass 29" runs just these (PASS29_REPORT=1 prints the whole table).

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local W0 = T.walker
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local Vector3 = (require("@lune/roblox") :: any).Vector3
	local BossCinema = require("../src/shared/BossCinema")
	local MissionRules = require("../src/shared/MissionRules")
	local NemesisMath = require("../src/shared/NemesisMath")
	local Progress = require("../src/shared/Progress")
	local SidekickRules = require("../src/shared/SidekickRules")
	local StoryPlan = require("../src/shared/StoryPlan")
	local Sim = require("./first30_sim")
	local S = Config.Story

	local cache: { [string]: string } = {}
	local function src(path: string): string
		if not cache[path] then
			cache[path] = fs.readFile(path)
		end
		return cache[path]
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end
	local SV = "src/server/Services/"
	local MS = SV .. "MissionService.luau"
	local NS = SV .. "NemesisService.luau"

	-- Act 3's gates before this pass (15 to 20, one a mission)
	local OLD_GATES = { [14] = 16, [15] = 17, [16] = 18, [17] = 19, [18] = 20 }
	local function before(): any
		local C = table.clone(Config)
		C.Story = table.clone(Config.Story)
		C.Story.missions = table.clone(Config.Story.missions)
		for num, lv in OLD_GATES do
			C.Story.missions[num] = table.clone(Config.Story.missions[num])
			C.Story.missions[num].minLevel = lv
		end
		return C
	end

	---------------------------------------------------------------------------
	-- #0 #1 the gates against the four typical heroes, to Act 3's end
	---------------------------------------------------------------------------
	local PROFILES = {
		{ key = "hero0", side = "hero", between = 0, label = "hero, story-first" },
		{ key = "hero2", side = "hero", between = 2, label = "hero, mixed" },
		{ key = "villain0", side = "villain", between = 0, label = "villain, story-first" },
		{ key = "villain2", side = "villain", between = 2, label = "villain, mixed" },
	}
	local runs: any = nil
	local function measure(): any
		if runs then
			return runs
		end
		runs = {}
		local OLD = before()
		for _, pr in PROFILES do
			local o =
				{ side = pr.side, between = pr.between, stopLevel = 15, stopStory = true, maxMinutes = 400 }
			runs[pr.key] = { old = Sim.run(OLD, o), new = Sim.run(Config, o) }
		end
		return runs
	end
	local function act3(r: any): (number, number)
		local a, b = r.missions[13], r.missions[18]
		local worst = 0
		for n = 14, 18 do
			worst = math.max(worst, r.waits[n] or 0)
		end
		return if a and b then (b.t - a.t) / 60 else math.huge, worst / 60
	end
	local function at(r: any, n: number): string
		local x = r.missions[n]
		return if x then string.format("%s L%d", Sim.fmt(x.t), x.level) else "-"
	end

	test(
		"Polish pass 29 #0: every story gate against when typical heroes reach it, to Act 3's end",
		function()
			local R = measure()
			local lines =
				{ "== Story gates vs typical heroes (entered at, before > after; wait at the gate) ==" }
			for n = 2, #S.missions do
				local m = S.missions[n]
				local row = { string.format("%2d %-17s gate %2d", n, m.name, m.minLevel) }
				if OLD_GATES[n] then
					row[1] = string.format("%2d %-17s gate %2d>%2d", n, m.name, OLD_GATES[n], m.minLevel)
				end
				for _, pr in PROFILES do
					local r = R[pr.key]
					local w = r.new.waits[n]
					table.insert(
						row,
						string.format(
							"%s: %s > %s%s",
							pr.key,
							at(r.old, n),
							at(r.new, n),
							if w then string.format(" (waits %.1f min)", w / 60) else ""
						)
					)
				end
				table.insert(lines, table.concat(row, " | "))
			end
			for _, pr in PROFILES do
				local r = R[pr.key]
				local a0, w0 = act3(r.old)
				local a1, w1 = act3(r.new)
				table.insert(
					lines,
					string.format(
						"%s: level 15 %s > %s, Act 3 %.1f > %.1f min, its longest gate wait %.1f > %.1f min, story done %s > %s",
						pr.label,
						Sim.fmt(r.old.levelAt[15]),
						Sim.fmt(r.new.levelAt[15]),
						a0,
						a1,
						w0,
						w1,
						Sim.fmt(r.old.t),
						Sim.fmt(r.new.t)
					)
				)
			end
			if process.env.PASS29_REPORT == "1" then
				print(table.concat(lines, "\n"))
			else
				print(table.concat(lines, "\n", #lines - 3))
			end
			for _, pr in PROFILES do
				local r = R[pr.key]
				local a0, w0 = act3(r.old)
				local a1, w1 = act3(r.new)
				check(r.new.missions[18] ~= nil, pr.label .. ": the walk reaches Act 3's finale")
				check(
					r.new.levelAt[15] == r.old.levelAt[15],
					pr.label .. ": level 15 lands where nate's card put it (gates past 15 only)"
				)
				check(a1 < a0, string.format("%s: Act 3 shorter (%.1f > %.1f min)", pr.label, a0, a1))
				check(
					w1 <= w0 and w1 <= 7,
					string.format("%s: no Act 3 gate holds the hero 7+ min (%.1f > %.1f)", pr.label, w0, w1)
				)
				if pr.side == "hero" then
					check(a1 <= 26, string.format("%s: Act 3 in 26 min or less (%.1f)", pr.label, a1))
				end
			end
		end
	)

	test("Polish pass 29 #1: Act 3's gates (Taken stays at 15, Become One at 20)", function()
		local want = { [13] = 15, [14] = 15, [15] = 16, [16] = 17, [17] = 18, [18] = 20 }
		for n, lv in want do
			check(S.missions[n].minLevel == lv, S.missions[n].name .. " opens at " .. lv)
		end
		-- nate's card untouched
		local mid = Config.Economy.levels.mid
		check(
			mid and mid.from == 10 and mid.to == 14 and mid.mult == 2.2,
			"levels 10 to 15 x2.2 (nate's card)"
		)
		-- the order still gates: an open mission needs the one before it
		local story = { missions = 0, choices = {}, opening = 1 }
		for k = 1, 13 do
			StoryPlan.clear(story, k)
		end
		check(StoryPlan.state(Config, story, 15, 14) == "open", "Uneasy Truce opens at 15 after Taken")
		check(StoryPlan.state(Config, story, 15, 15) == "locked", "Guardian Protocol waits for Uneasy Truce")
		-- the Hero Hall gatekeepers a level lower still fight like story bosses (Boss cinema's band)
		local B = Config.Cinema.boss.solo
		for _, st in S.missions[16].hero do
			if st.kind == "boss" and st.enemy then
				local s = BossCinema.soloSeconds(Config, st.enemy, 17, st.hpMult or 1, false)
				check(s >= B.min and s <= B.max, string.format("%s at 17: %.0f s solo", st.enemy, s))
			end
		end
	end)

	---------------------------------------------------------------------------
	-- The party's picks and first clears (the real MissionService on the walker)
	---------------------------------------------------------------------------

	-- a party entered by hand: rows { side, level, cleared (missions cleared), picks (earlier choices' option) }
	local function party(num: number, rows: { any }): (any, { any })
		local W = W0.boot()
		local list = {}
		for i, r in rows do
			local p, story = W0.newPlayer(W, r.side, r.level)
			p.Name, p.UserId = "P29_" .. i, 2900 + i
			W.heroes[p].id = i
			W.heroes[p].mobility = "speed"
			W.heroes[p].pos = W.heroes[p].pos + Vector3.new(i * 3, 0, 0)
			story.opening = true
			for k = 1, r.cleared do
				W.StoryPlan.clear(story, k)
			end
			for _, ch in S.choices do
				if ch.mission <= r.cleared then
					story.choices[ch.num] = 1
				end
			end
			table.insert(list, { p = p, story = story })
		end
		W.Mission.partyOf = function()
			local out = {}
			for i = 2, #list do
				table.insert(out, list[i].p)
			end
			return out
		end
		local ok, why = W.Mission.enter(list[1].p, num)
		check(ok, "entered mission " .. num .. " (" .. tostring(why) .. ")")
		for _ = 1, 20 do
			W.run(0.1)
		end
		return W, list
	end
	-- the run to its end from its last stage (never a choice), then the trip home and the broadcast's delay
	local function finish(W: any, p: any)
		local run = W.Mission.runOf(p)
		if not run then
			return
		end
		W.Mission.jumpStage(p, run.stages)
		W.Mission.skipStep(p)
		for _ = 1, 150 do
			W.run(0.1)
		end
	end
	local function choiceStage(num: number, side: string): (number, number)
		for i, st in S.missions[num][side] do
			if st.kind == "choice" then
				return i, st.choice
			end
		end
		return 0, 0
	end
	local function sent(W: any, name: string, player: any): number
		local n = 0
		for _, e in W.log do
			if e.name == name and e.player == player then
				n += 1
			end
		end
		return n
	end

	test("Polish pass 29 #2: picks the run keeps (MissionRules.withPicks, picksToTake)", function()
		local mine = { 0, 2, 0 }
		local merged = MissionRules.withPicks(mine, { [1] = 1, [2] = 1 })
		check(merged[1] == 1 and merged[2] == 1 and merged[3] == 0, "the run's picks on top of the chooser's")
		check(mine[1] == 0 and mine[2] == 2, "a copy: the saved picks never move")
		check(MissionRules.withPicks(mine, nil) == mine, "no picks reads as before")
		local take = MissionRules.picksToTake({ 0, 2, 0 }, { [3] = 2, [1] = 1, [2] = 1 })
		check(
			#take == 2 and take[1][1] == 1 and take[1][2] == 1 and take[2][1] == 3,
			"only the empty slots, in order"
		)
		check(#MissionRules.picksToTake({ 1 }, nil) == 0, "nothing to take")
	end)

	test(
		"Polish pass 29 #3 #4: a member who was not asked takes the party's pick with the first clear",
		function()
			if not T.place or not W0 then
				return
			end
			local num = 0
			for n = 2, 6 do
				if choiceStage(n, "hero") > 0 then
					num = n
					break
				end
			end
			check(num > 0, "an Act 1 mission with a hero choice")
			local m = S.missions[num]
			local W, list = party(num, {
				{ side = "hero", level = m.minLevel + 2, cleared = num - 1 },
				{ side = "hero", level = m.minLevel + 2, cleared = num - 1 },
			})
			local lead, mate = list[1], list[2]
			local stage, c = choiceStage(num, "hero")
			W.Mission.jumpStage(lead.p, stage)
			for _ = 1, 5 do
				W.run(0.1)
			end
			local ok, why = W0.answer(W, lead.p, 2)
			check(ok, "the leader answers (" .. tostring(why) .. ")")
			for _ = 1, 20 do
				W.run(0.1)
			end
			local run = W.Mission.runOf(lead.p)
			check(
				run and run.picked and run.picked.hero and run.picked.hero[c] == 2,
				"the run keeps the pick"
			)
			check(mate.story.choices[c] == 0, "the mate was never asked")
			finish(W, lead.p)
			check(lead.story.choices[c] == 2, "the leader's own pick")
			check(StoryPlan.cleared(mate.story, num), "the mate's first clear")
			check(
				mate.story.choices[c] == 2,
				"and the party's pick in the mate's story (it stayed unanswered for good: "
					.. tostring(mate.story.choices[c])
					.. ")"
			)
			check(#W.errors == 0, "no script errors: " .. (W.errors[1] or ""))
			check(
				has(MS, "MissionRules.withPicks(if story then story.choices else {}, run.picked"),
				"branches read it"
			)
		end
	)

	test(
		"Polish pass 29 #5: a lead handed to a member behind in the story clears nothing out of order",
		function()
			if not T.place or not W0 then
				return
			end
			local num = 4
			local m = S.missions[num]
			local W, list = party(num, {
				{ side = "hero", level = m.minLevel + 2, cleared = num - 1 },
				{ side = "hero", level = m.minLevel + 2, cleared = 1 },
			})
			local lead, mate = list[1], list[2]
			W.Mission.leave(lead.p)
			for _ = 1, 20 do
				W.run(0.1)
			end
			local run = W.Mission.runOf(mate.p)
			check(run ~= nil and run.player == mate.p, "the mate leads now")
			finish(W, mate.p)
			check(sent(W, "MissionResult", mate.p) >= 1, "the mate is paid the clear")
			check(
				not StoryPlan.cleared(mate.story, num),
				"but mission " .. num .. " is not cleared with 2 and 3 still to play"
			)
			check(
				StoryPlan.nextMission(Config, mate.story) == 2,
				"the mate's story still points at mission 2"
			)
			check(#W.errors == 0, "no script errors: " .. (W.errors[1] or ""))
		end
	)

	test(
		"Polish pass 29 #6: a friend up to 2 levels under the gate gets the first clear (SidekickRules.storyLevel)",
		function()
			local SK = Config.Sidekick
			check(SK.storySlack == 2, "Sidekick.storySlack 2")
			check(
				SidekickRules.storyLevel(SK, 14, 15, 15) == 15,
				"14 in a level 15 run of a level 15 mission"
			)
			check(SidekickRules.storyLevel(SK, 13, 16, 15) == 15, "13, two under")
			check(SidekickRules.storyLevel(SK, 12, 20, 15) == 12, "three under: their own level")
			check(SidekickRules.storyLevel(SK, 18, 18, 15) == 18, "over the gate: their own level")
			if not T.place or not W0 then
				return
			end
			local num = 13 -- Taken, level 15
			local W, list = party(num, {
				{ side = "hero", level = 15, cleared = num - 1 },
				{ side = "hero", level = 14, cleared = num - 1 },
				{ side = "hero", level = 12, cleared = num - 1 },
			})
			finish(W, list[1].p)
			check(StoryPlan.cleared(list[1].story, num), "the leader clears Taken")
			check(
				StoryPlan.cleared(list[2].story, num),
				"the friend a level short does too (they played it all)"
			)
			check(not StoryPlan.cleared(list[3].story, num), "three levels short: paid, not cleared")
			check(#W.errors == 0, "no script errors: " .. (W.errors[1] or ""))
		end
	)

	test("Polish pass 29 #7: a chooser acts behind picks for the run, not their own story", function()
		if not T.place or not W0 then
			return
		end
		-- a mission where both sides answer a card at the same stage
		local num, stage, hc, vc = 0, 0, 0, 0
		for n = 3, 12 do -- (past the Safehouse: the friend below has cleared only the prologue)
			local hs, h = choiceStage(n, "hero")
			local vs, v = choiceStage(n, "villain")
			if hs > 0 and hs == vs then
				num, stage, hc, vc = n, hs, h, v
				break
			end
		end
		check(num > 0, "a mission with both sides' cards at one stage")
		local m = S.missions[num]
		local W, list = party(num, {
			{ side = "hero", level = m.minLevel + 2, cleared = num - 1 },
			{ side = "villain", level = m.minLevel + 2, cleared = 1 },
		})
		local lead, mate = list[1], list[2]
		W.Mission.jumpStage(lead.p, stage)
		for _ = 1, 5 do
			W.run(0.1)
		end
		local ok, why = W0.answer(W, mate.p, 1)
		check(ok, "the villain side's only member is asked (" .. tostring(why) .. ")")
		for _ = 1, 5 do
			W.run(0.1)
		end
		local run = W.Mission.runOf(lead.p)
		check(
			run and run.picked and run.picked.villain and run.picked.villain[vc] == 1,
			"the run reads the pick"
		)
		check(
			(mate.story.choices[vc] or 0) == 0,
			"their own story keeps the card for when they reach mission " .. num
		)
		W0.answer(W, lead.p, 1)
		for _ = 1, 5 do
			W.run(0.1)
		end
		check(lead.story.choices[hc] == 1, "the leader's pick is saved as before")
		check(#W.errors == 0, "no script errors: " .. (W.errors[1] or ""))
	end)

	test("Polish pass 29 #8: the act's ending broadcast only for members whose story it ends", function()
		if not T.place or not W0 then
			return
		end
		local num = 6 -- Live, Act 1's ending
		check(StoryPlan.ending(Config, num) ~= nil, "Live has an ending broadcast")
		local m = S.missions[num]
		local W, list = party(num, {
			{ side = "hero", level = m.minLevel + 2, cleared = num - 1 },
			{ side = "hero", level = m.minLevel + 2, cleared = 2 },
		})
		finish(W, list[1].p)
		check(sent(W, "StoryBroadcast", list[1].p) == 1, "the leader's act ends")
		check(sent(W, "StoryBroadcast", list[2].p) == 0, "a friend three missions behind gets no act ending")
		check(#W.errors == 0, "no script errors: " .. (W.errors[1] or ""))
	end)

	---------------------------------------------------------------------------
	-- The Nemesis Showdown
	---------------------------------------------------------------------------

	test(
		"Polish pass 29 #9 #10: a Showdown's summons and drones fight in its phase and go with it",
		function()
			check(
				has(NS, "local function robotAt(e: Enc, kind: string, at: Vector3): number?"),
				"one spawn for its robots"
			)
			check(has(NS, "EnemyService.setPhase(id, phase)"), "into the nemesis's phase")
			local _, n = string.gsub(src(NS), "EnemyService%.spawnAt%(", "")
			check(n == 2, "only robotAt and the nemesis itself spawn (" .. n .. ")")
			check(has(NS, "clearRobots(e)\n\t\t\t\tencs[player] = nil"), "a Showdown's end clears them")
			check(Config.MapSites.on.arena == true, "(why: the Showdown's arena plays phased on the map)")
		end
	)

	test("Polish pass 29 #11: the Heal Drone never outheals a Showdown", function()
		local N = Config.Nemesis
		local heal
		for _, t in N.traits do
			if t.id == "healDrone" then
				heal = t
			end
		end
		check(NemesisMath.healRate(N, heal, false) == heal.heal, "the city keeps 1.5% a second")
		check(NemesisMath.healRate(N, heal, true) == N.showdown.heal, "a Showdown its own")
		-- the solo model (Boss cinema's hero), a third of the hits on its weak back (x2): plates, the drone and cloak
		local function seconds(level: number, rank: number, h: number): number
			local t0 = BossCinema.soloSeconds(
				Config,
				N.body,
				level,
				NemesisMath.hpMult(N, false, rank) * N.showdown.hpMult,
				false
			) / (1 + (N.weakMult - 1) / 3) / 0.75 / 0.9
			local rate = 1 / t0 - h
			return if rate <= 0 then math.huge else 1 / rate
		end
		local B = Config.Cinema.boss.solo
		local rows = {}
		for _, L in { N.minLevel, 15, 20, 30 } do
			local was, now = seconds(L, 2, heal.heal), seconds(L, 2, N.showdown.heal)
			local r1 = seconds(L, 1, N.showdown.heal)
			table.insert(
				rows,
				string.format(
					"L%d rank 2 %s > %.0f s (rank 1 %.0f s)",
					L,
					if was == math.huge then "never" else string.format("%.0f", was),
					now,
					r1
				)
			)
			check(
				r1 >= B.min and r1 <= B.max,
				string.format("rank 1 at %d in the story bosses' band (%.0f s)", L, r1)
			)
			check(now < 160, string.format("rank 2 at %d falls (%.0f s)", L, now))
		end
		check(
			seconds(15, 2, heal.heal) > 300,
			"(before: a rank 2 with plates, the drone and cloak took 5+ minutes)"
		)
		check(
			seconds(15, 3, heal.heal) > 3 * seconds(15, 3, N.showdown.heal),
			"(and a rank 3 more than three times as long)"
		)
		print("Showdown solo, plates + Heal Drone + cloak: " .. table.concat(rows, "; "))
	end)

	---------------------------------------------------------------------------
	-- Task forces, the unlock line
	---------------------------------------------------------------------------

	test(
		"Polish pass 29 #12 #13: a task force is one clear, and its weekly double is the run's Renown",
		function()
			check(
				has(MS, "local lastLeg = not run.tf or (run.leg or 1) >= (run.m.legs or 1)"),
				"Cleared on the last leg"
			)
			local TFS = SV .. "TaskForceService.luau"
			check(
				has(TFS, "run.legRenown[player] = (run.legRenown[player] or 0) + (out.renown or 0)"),
				"every leg adds up"
			)
			check(has(TFS, "local extra = math.floor(total * (mult - 1) + 0.5)"), "the double on the total")
		end
	)

	test("Polish pass 29 #14: with the story, every act's next mission is named as an unlock", function()
		local story = { missions = 0, choices = {}, opening = 1 }
		for k = 1, 12 do
			StoryPlan.clear(story, k)
		end
		local taken = S.missions[13]
		check(
			string.find(Progress.unlockAt(Config, taken.minLevel, story) or "", taken.name, 1, true) ~= nil,
			"level 15 names Taken for a hero on it"
		)
		local _, what = Progress.nextUnlock(Config, 14, story)
		check(string.find(what or "", taken.name, 1, true) ~= nil, "NEXT LV reads it: " .. tostring(what))
		check(
			string.find(Progress.unlockAt(Config, 16, story) or "", S.missions[15].name, 1, true) == nil,
			"never a mission still behind another"
		)
		check(
			string.find(Progress.unlockAt(Config, taken.minLevel) or "", taken.name, 1, true) == nil,
			"without the story only Act 1's, as before"
		)
	end)

	test("Polish pass 29 #15: a chooser saves the pick only when the mission is theirs", function()
		check(
			has(
				MS,
				"local saves = StoryPlan.cleared(story, run.num) or StoryPlan.canEnter(Config, story, ownLevel, run.num)"
			),
			"the rule"
		)
		check(
			has(MS, "local canClear = StoryPlan.canEnter(Config, story, storyLevel, run.num)"),
			"first clears too"
		)
		check(not has(MS, "player == run.player or StoryPlan.canEnter"), "no leader's free pass")
		check(has(MS, "if hasEnding and storyDone[player]"), "the broadcast")
	end)

	test("Polish pass 29 #16: the Showdown button says why when it cannot start", function()
		check(
			has(NS, "if hero.scene or encs[player] then\n\t\t-- (polish pass 29)")
				or has(NS, "if hero.scene or encs[player] then"),
			"in a scene or mid-ambush"
		)
		check(
			has(NS, 'Net.fire("Toast", player, { id = "missionRefused", reason = "busy" })'),
			"the busy toast"
		)
	end)
end
