-- gaps138 (nate 2026-12-19: "a lot of these cutscenes aren't cinematic enough for me. especially these last two.
-- but throughout the game as well"): every mission camera beat is cut like a film (Shared.CinemaPlan.beat,
-- Config.Cinema.beat; Fx.StoryFx). ONLY="Gaps138" runs just these.
return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local CinemaPlan = require("../src/shared/CinemaPlan")
	local StoryPlan = require("../src/shared/StoryPlan")
	local B = Config.Cinema.beat

	test(
		"Gaps138 cinema: every mission camera beat cuts on its lines, back to back, never one long shot",
		function()
			local beats, problems, single = 0, {}, 0
			local buf = table.create(6, 0)
			for _, m in Config.Story.missions do
				for _, side in { "hero", "villain" } do
					for si, st in m[side] or {} do
						if st.kind ~= "scene" then
							continue
						end
						beats += 1
						local seconds = StoryPlan.sceneSeconds(Config, st)
						local cues = StoryPlan.sceneTimed(Config, st, side, {})
						local hero = { 0, 3, 40 }
						local speakers = { lodestar = { 12, 0, 0 } }
						local shots = CinemaPlan.beat(Config, {
							hero = hero,
							focus = { 0, 0, 0 },
							seconds = seconds,
							cues = cues,
							speakers = speakers,
							seed = m.num + si,
						})
						local where = m.id .. " " .. side .. " " .. si
						if #shots == 0 or shots[1].t0 ~= 0 then
							table.insert(problems, where .. " starts late")
							continue
						end
						if seconds >= 10 and #shots < 3 then
							single += 1
							table.insert(
								problems,
								where .. " only " .. #shots .. " shots in " .. seconds .. " s"
							)
						end
						for i, s in shots do
							check(
								CinemaPlan.KINDS[s.kind] == true,
								where .. " shot kind " .. tostring(s.kind)
							)
							local nxt = shots[i + 1]
							if nxt and math.abs(nxt.t0 - s.t1) > 1e-6 then
								table.insert(problems, where .. " gap at " .. s.t1)
							end
							if s.t1 - s.t0 > B.maxShot * 1.5 + 0.01 and i > 1 then
								table.insert(problems, where .. " a " .. (s.t1 - s.t0) .. " s shot")
							end
							if i > 1 and i < #shots and s.t1 - s.t0 < 1.0 then
								table.insert(problems, where .. " a flash cut")
							end
							CinemaPlan.sample(s, 0.5, buf)
							if buf[2] < -1 then
								table.insert(problems, where .. " camera under the floor")
							end
							local d = math.sqrt(
								(buf[1] - buf[4]) ^ 2 + (buf[2] - buf[5]) ^ 2 + (buf[3] - buf[6]) ^ 2
							)
							if d < 2 then
								table.insert(problems, where .. " camera on its subject")
							end
						end
						check(math.abs(shots[#shots].t1 - seconds) < 1e-6, where .. " ends with the beat")
						-- a line Lodestar says is framed on him, near
						for _, c in cues do
							if c.who == "lodestar" and c.at >= B.open then
								local s = CinemaPlan.at(shots, c.at + 0.7)
								if s and s.at and math.abs(s.t0 - c.at) < 0.7 then
									local dl = math.sqrt((s.at[1] - 12) ^ 2 + s.at[3] ^ 2)
									if dl > 1 then
										table.insert(problems, where .. " Lodestar's line not on him")
									end
								end
							end
						end
					end
				end
			end
			check(beats >= 40, beats .. " camera beats")
			check(
				#problems == 0,
				#problems .. ": " .. table.concat(problems, "; ", 1, math.min(#problems, 6))
			)
			check(single == 0, single .. " long beats still one shot")
		end
	)

	test("Gaps138 cinema: StoryFx plays the planned cuts", function()
		local fx = fs.readFile("src/client/Fx/StoryFx.luau")
		local ps = string.match(fx, "local function playScene.-\nend\n") or ""
		check(
			string.find(ps, "CinemaPlan.beat(Config", 1, true) ~= nil,
			"the beat's shots come from CinemaPlan.beat"
		)
		check(
			string.find(ps, "StoryPlan.sceneTimed", 1, true) ~= nil,
			"cut on the same line times the subtitles use"
		)
		check(string.find(ps, "shots = shots", 1, true) ~= nil, "and are played")
	end)

	-- gaps144 (nate, for release: "finish it, and make sure it is correct"): the named scenes with shots (side quest
	-- steps, closing scenes) cut the same way, on the step's lines as GuideHud reads them, the giver close
	test("Gaps144 cinema: every side quest scene cuts on its lines with the speaker close", function()
		local GuidePlan = require("../src/shared/GuidePlan")
		check(B.scenes == true and type(B.speakerRange) == "number", "Config.Cinema.beat.scenes is on")
		local problems, plays, closeOk, closeAll = {}, 0, 0, 0
		local buf = table.create(6, 0)
		local function plan(_id: string, def: any, lines: { any }?, where: string)
			local cues, free = {}, 0
			for _, l in lines or {} do
				local text = GuidePlan.lineText(l, "hero")
				if text then
					table.insert(cues, { at = free + 0.3, who = l.who })
					free += StoryPlan.readTime(Config, text)
				end
			end
			if #cues == 0 then
				for _, l in def.lines or {} do
					if type(l.at) == "number" then
						table.insert(cues, { at = l.at, who = l.who })
					end
				end
			end
			local speakers = {}
			for _, c in cues do
				if c.who then
					speakers[c.who] = { 10, 0, -6 }
				end
			end
			local seconds = CinemaPlan.length(def)
			local look = def.shots[1].at or { 0, 3, 0 }
			local shots = CinemaPlan.beat(Config, {
				hero = { 0, 3, 0 },
				focus = { 4 + look[1], look[2] - 3, -18 + look[3] },
				seconds = seconds,
				cues = cues,
				speakers = speakers,
				seed = def.bit or 0,
			})
			plays += 1
			if #shots < 2 or shots[1].t0 ~= 0 or math.abs(shots[#shots].t1 - seconds) > 1e-6 then
				table.insert(problems, where .. " does not cover its " .. seconds .. " s")
				return
			end
			for i, sh in shots do
				local nxt = shots[i + 1]
				if nxt and math.abs(nxt.t0 - sh.t1) > 1e-6 then
					table.insert(problems, where .. " gap at " .. sh.t1)
				end
				if i > 1 and i < #shots and sh.t1 - sh.t0 < 1.0 then
					table.insert(problems, where .. " a flash cut")
				end
				for _, k in { 0, 0.5, 1 } do
					CinemaPlan.sample(sh, k, buf)
					for j = 1, 6 do
						if buf[j] ~= buf[j] then
							table.insert(problems, where .. " NaN")
						end
					end
					if buf[2] < -1 then
						table.insert(problems, where .. " camera under the floor")
					end
				end
			end
			-- a line said after the crane opens starts a shot near its speaker
			for _, c in cues do
				if c.who and c.at >= B.open and c.at < seconds - B.minShot then
					local sh = CinemaPlan.at(shots, c.at + 0.2)
					if sh and sh.at and math.abs(sh.t0 - c.at) < 0.7 then
						closeAll += 1 -- (a cut on this line: lines closer than a shot's least share one)
						local dl = math.sqrt((sh.at[1] - 10) ^ 2 + (sh.at[3] + 6) ^ 2)
						if dl < 1.5 then
							closeOk += 1
						end
					end
				end
			end
		end
		for cid, chain in Config.SideQuests.chains do
			for si, step in chain.steps or {} do
				local def = step.scene and Config.Cinema.scenes[step.scene]
				if def and def.client and def.shots then
					plan(step.scene, def, step.lines, tostring(cid) .. " step " .. si)
				end
			end
			local dn = chain.doneScene and Config.Cinema.scenes[chain.doneScene]
			if dn and dn.client and dn.shots then
				plan(chain.doneScene, dn, nil, tostring(cid) .. " done")
			end
		end
		for id, def in Config.Cinema.scenes do
			if def.client and def.shots then
				plan(id, def, nil, id)
			end
		end
		check(plays >= 33, "the scenes with shots were planned (" .. plays .. ")")
		check(
			#problems == 0,
			"every scene plans cleanly: " .. table.concat(problems, "; ", 1, math.min(#problems, 6))
		)
		check(
			closeAll > 0 and closeOk == closeAll,
			"the speaker is close on their line (" .. closeOk .. "/" .. closeAll .. ")"
		)
		local cc = fs.readFile("src/client/Controllers/CinemaClient.luau")
		check(string.find(cc, "CinemaPlan.beat(Config", 1, true) ~= nil, "playScene plans the cuts")
		local sh = fs.readFile("src/client/Ui/StoryHud.luau")
		check(
			string.find(sh, "cues = if #cues > 0 then cues else nil", 1, true) ~= nil,
			"a step's lines are the cues"
		)
	end)
end
