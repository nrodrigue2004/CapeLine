-- Scene actors (missions lane, 2026-11-23; nate's Studio playtest: "the copy or radiant doesnt show up on the
-- cutscenes but they show up after it ends"). Every mission camera beat whose focus is the spot a later step's
-- fake, boss or evil twin spawns at (Shared.StoryPlan.sceneActor), walked on the real MissionService with
-- tests/missions_walk_test.luau's walker, for both sides and both sets of picks: from the beat's first tick that
-- robot stands at the focus (within a few studs; a twin on its ring), held (no AI, untouchable) and not counted as
-- a step robot for the whole beat and the steps between, and the step that spawns it adopts that very robot and
-- lets it go (no respawn, no pop). Plus the people a beat shows in person (StoryPlan.sceneBodies): Lodestar where
-- a beat names no spot (Most Wanted's end), Patch and the radio voices never. ONLY="Scene actors" runs these.

return function(T: any)
	local test, check = T.test, T.check
	local Config = T.Config
	local StoryPlan = (require :: any)("../src/shared/StoryPlan")
	local W0 = T.walker
	local S = Config.Story

	-- the missions with a scene actor on some side and set of picks
	local function actorMissions(): { number }
		local out = {}
		for num, m in S.missions do
			if m.hero and not m.opening then
				local any = false
				for _, side in { "hero", "villain" } do
					for pick = 1, 2 do
						local ch = {}
						for k = 1, 40 do
							ch[k] = pick
						end
						for i = 1, StoryPlan.stages(Config, num) do
							if StoryPlan.sceneActor(Config, num, i, side, ch) then
								any = true
							end
						end
					end
				end
				if any then
					table.insert(out, num)
				end
			end
		end
		return out
	end

	test("Scene actors: the beats that name a fake, boss or twin", function()
		local list = actorMissions()
		local want = { 3, 4, 6, 16, 18 } -- Framed's Radiant, The Copy, Live's Bulwark, Hero Hall, Become One's Crane
		for _, n in want do
			check(table.find(list, n) ~= nil, "mission " .. n .. " has a scene actor")
		end
		-- a beat on the cracked fake (the kept one) and one before a choice have none
		check(
			StoryPlan.sceneActor(Config, 3, 6, "hero", {}) == nil,
			"Framed's proof beat shows the kept fake"
		)
		check(
			StoryPlan.sceneActor(Config, 5, 3, "hero", {}) == nil,
			"The Signal's mast beat stops at its choice"
		)
		-- who has a body: Vanta in person at the truce, never Patch, the Chairman or the hooded insider
		local m14 = S.missions[14]
		local b = StoryPlan.sceneBodies(Config, 14, 5, m14.hero[5], "hero", {})
		check(table.find(b, "vanta") ~= nil and table.find(b, "patch") == nil, "the truce beat shows Vanta")
		check(table.find(b, "chairman") == nil, "the Chairman is a voice on the radio")
		local b5 = StoryPlan.sceneBodies(Config, 5, 3, S.missions[5].hero[3], "hero", {})
		check(#b5 == 0, "the insider is radio only")
		local b8 = StoryPlan.sceneBodies(Config, 8, 9, S.missions[8].hero[9], "hero", {})
		check(table.find(b8, "lodestar") == nil, "The Line's end: Lodestar calls in (comms)")
		local b7 = StoryPlan.sceneBodies(Config, 7, 7, S.missions[7].hero[7], "hero", {})
		check(table.find(b7, "lodestar") ~= nil, "Most Wanted's end: Lodestar is there in person")
		local b2 = StoryPlan.sceneBodies(Config, 2, 1, S.missions[2].hero[1], "hero", {})
		check(table.find(b2, "lodestar") == nil, "the Safehouse beat already stands Lodestar at the door")
		local b3 = StoryPlan.sceneBodies(Config, 3, 2, S.missions[3].hero[2], "hero", {})
		check(table.find(b3, "radiant") == nil, "Radiant's body is the scene actor")
	end)

	test(
		"Scene actors: every focus character stands there from the first tick, held, and is the step's own",
		function()
			if not (T.place and W0) then
				return
			end
			local walks, beats, adopted = 0, 0, 0
			for _, num in actorMissions() do
				local m = S.missions[num]
				local own = nil
				for _, ch in S.choices do
					if ch.mission == num then
						own = ch
					end
				end
				for _, side in { "hero", "villain" } do
					for earlier = 1, 2 do
						local opts = if own then #own[side] else 1
						for o = 1, opts do
							local name = string.format("%s %s option %d (earlier %d)", m.id, side, o, earlier)
							local seenTrack: { [any]: boolean } = {}
							local pending: { [any]: any } = {} -- actor step -> { ids, name }
							local sceneIds: { [any]: { number } } = {}
							local function onTick(run: any, W: any, story: any, player: any)
								for _, t in run.tracks do
									local st = t.st
									if st and not t.done then
										if st.kind == "scene" and not seenTrack[t] then
											seenTrack[t] = true
											-- (the walker's own Config, from the place: its step tables are the run's)
											local j, s = W.StoryPlan.sceneActor(
												W.Config,
												num,
												run.stage,
												side,
												story.choices
											)
											if s then
												beats += 1
												local f = run.layout.points[st.focus]
												local reach = if s.kind == "twin" then 11 else 4
												local ids = {}
												for id, e in W.enemies do
													local d = math.sqrt(
														(e.x - f[1]) ^ 2 + (e.y - f[2]) ^ 2 + (e.z - f[3]) ^ 2
													)
													if e.alive and e.held and d <= reach then
														table.insert(ids, id)
													end
												end
												check(
													#ids == 1,
													string.format(
														"%s stage %d: one held %s at the focus %s from the first tick (%d)",
														name,
														run.stage,
														tostring(s.enemy or "twin"),
														st.focus,
														#ids
													)
												)
												if s.kind ~= "twin" and ids[1] then
													check(
														W.enemies[ids[1]].kind == s.enemy,
														name
															.. ": the actor is the step's own robot ("
															.. tostring(W.enemies[ids[1]].kind)
															.. ")"
													)
												end
												if s.dress and ids[1] then
													check(
														W.enemies[ids[1]].dress == s.dress,
														name .. ": dressed from the first frame"
													)
												end
												pending[s] = { ids = ids, stage = run.stage, j = j }
												sceneIds[t] = ids
											end
										end
										-- every tick of the beat and the steps before the actor's: held, untouchable, alive and
										-- never one of a step's counted robots
										for _, p in pending do
											if not p.done and run.stage < p.j then
												for _, id in p.ids do
													local e = W.enemies[id]
													check(
														e.alive
															and e.untouchable == true
															and W.Enemy.untouchable(id),
														name .. ": the actor cannot be hurt before its step"
													)
													check(
														t.enemies[id] == nil,
														name .. ": the held actor is no step's robot"
													)
												end
											end
										end
										local p = pending[st]
										if p and not p.done then
											p.done = true
											local id = if st.kind == "fake"
												then t.fakeId
												elseif st.kind == "boss" then t.bossId
												else t.twinOf[player]
											check(
												id ~= nil and id == p.ids[1],
												string.format(
													"%s stage %d: the %s step adopts the beat's actor (%s vs %s)",
													name,
													run.stage,
													st.kind,
													tostring(id),
													tostring(p.ids[1])
												)
											)
											local e = id and W.enemies[id]
											check(
												e ~= nil and not e.held and not e.untouchable,
												name .. ": and turns its AI on"
											)
											check(
												id ~= nil and t.enemies[id] == true,
												name .. ": it is the step's robot now"
											)
											if id == p.ids[1] then
												adopted += 1
											end
										end
									end
								end
							end
							local r = W0.walk(num, side, o, earlier, nil, nil, { onTick = onTick })
							walks += 1
							check(r.stuck == nil, name .. ": " .. tostring(r.stuck))
							check(r.finished, name .. ": the result card comes")
							check(#r.errors == 0, name .. ": no script errors: " .. (r.errors[1] or ""))
							for s, p in pending do
								check(
									p.done == true,
									name .. ": the " .. s.kind .. " step came for its actor"
								)
							end
							-- nothing held is left behind once the run is over
							for _, e in r.W.enemies do
								check(not (e.alive and e.held), name .. ": no held actor outlives the run")
							end
						end
					end
				end
			end
			check(
				walks >= 20 and beats >= 20 and adopted == beats,
				string.format("walks %d, beats %d, adopted %d", walks, beats, adopted)
			)
		end
	)

	test("Scene actors: Lodestar stands in a beat that names no spot for him", function()
		if not (T.place and W0) then
			return
		end
		local r = W0.walk(7, "hero", 1, 1)
		local got = false
		for _, e in r.log do
			local d = e.data
			if
				e.name == "MissionState"
				and type(d) == "table"
				and d.kind == "scene"
				and d.step == 7
				and d.lodestar
			then
				got = true
			end
		end
		check(got, "Most Wanted's last beat stands Lodestar beside the focus")
		check(#r.errors == 0, "no script errors: " .. (r.errors[1] or ""))
	end)
end
