-- Mission QA (missions lane, 2026-11-23; nate: missions are "glitchy": a Radiant soft-lock after hitting a boss in
-- the air with no flight, ~50 robots in mission 3, tiny armored cars, side quests that "can't load", "I didn't know
-- what to do"). A hard audit of every story mission (Acts 1 to 3) and every side quest chain, as data checks plus
-- headless walks on the real MissionService (tests/missions_walk_test.luau's walker), for every mobility pick:
--   * every spot a step makes the hero stand at, press, carry from or hit stands on a floor, within what the pick
--     with the least free height (no wall, no line) reaches: Flight, Leap, Swing, Acrobat and Super-speed alike
--   * every mission finishes solo for each pick and in a squad of 3 (both sides), on Heroic too
--   * a cracked fake left in the air comes down (the Radiant soft-lock); a robot out of reach comes back down
--     beside the hero after Config.Story.failsafe.after s (not when a member flies); a step with no progress for
--     failsafe.stall s offers SKIP AHEAD (toast, tracker flag) and SKIP AHEAD moves the side on
--   * a run's wave robots stay under Config.Story.waveCap across both sides' tracks (a mixed squad got twice the cap)
--   * every located step sends a marker, Hero Hall's gatekeepers' at their own gates
--   * side quests: street race rings stand on the street (they were 30 to 66 studs up in the air), every pocket
--     layout is known, every step kind is run, every refusal has words on screen
--   * set pieces next to the hero are sized like the things they are (the armored van ~16 studs long)
-- Called from tests/run.luau. ONLY="Mission QA" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local W0 = T.walker
	local fs = require("@lune/fs")
	local roblox = require("@lune/roblox")
	local PocketLayout = require("../src/shared/PocketLayout")
	local MapSites = require("../src/shared/MapSites")
	local MissionRules = require("../src/shared/MissionRules")
	local SideQuestSites = require("../src/shared/SideQuestSites")
	local StoryArtKit = require("../src/shared/StoryArtKit")
	local Rng = require("../src/shared/Rng")
	local S = Config.Story
	local F = S.failsafe
	local HERO = 5.5 -- the hero's height in studs (the blocky R15 body)
	local STAND = 4.6 -- a spot may sit this far over its floor (Map sites' own rule; prompts reach 12)

	-- How high each pick gets off flat open ground with nothing to climb (studs); walls, roofs and lines take
	-- every pick higher, so a spot ON a floor is reachable by all of them, a spot in the air only by this much
	local M = Config.Move
	local g = M.airGravity
	local mob = M.mobility
	local REACH = {
		flight = math.huge,
		leap = mob.leap.apex * mob.leap.minCharge,
		swing = mob.swing.sky.up,
		acrobat = (mob.acrobat.jumps + 1) * mob.acrobat.jump ^ 2 / (2 * g),
		speed = mob.speed.hop.up ^ 2 / (2 * g),
	}
	local PICKS = M.mobilityOrder
	local least = math.huge
	for _, pick in PICKS do
		least = math.min(least, REACH[pick])
	end

	local function stepsOf(m: any, side: string): { any }
		local out = table.clone(m[side] or {})
		for _, st in (m.branches and m.branches[side]) or {} do
			table.insert(out, st)
		end
		return out
	end

	-- the spots a step makes the hero go to (static layout points)
	local function spotsOf(l: any, st: any): { { any } }
		local out = {}
		local function add(tag, p)
			table.insert(out, { tag, p })
		end
		local k = st.kind
		if k == "reach" then
			add("reach " .. tostring(st.at), l.points[st.at])
		elseif k == "hold" then
			local list = if st.at then { l.points[st.at] } else l.lists[st.list or "stations"]
			for i = 1, st.points or 1 do
				add("ring " .. i, list and list[i])
			end
		elseif k == "break" and st.train then
			add("train", l.points.trainStart)
		elseif k == "break" then
			local list = if st.at then { l.points[st.at] } else l.lists[st.list or "crates"]
			for i = 1, st.points or 1 do
				add("target " .. i, list and list[i])
			end
		elseif k == "find" and not st.keepFake then
			local list = if st.at then { l.points[st.at] } else l.lists[st.list or "clues"]
			for i = 1, st.points or 1 do
				add("spot " .. i, list and list[i])
			end
		elseif k == "carry" then
			local list = l.lists[st.list or "people"]
			for i = 1, st.points or 1 do
				add("person " .. i, list and list[i])
			end
			add("drop pad", l.points[st.to or "spawn"])
		elseif k == "talk" then
			add("talk", l.points[st.at or "spawn"])
		elseif k == "boss" or k == "fake" or k == "twin" then
			add(k, l.points[st.at or "boss"])
		elseif k == "chase" then
			for i, p in l.lists.path or {} do
				add("path " .. i, p)
			end
		elseif k == "defeat" then
			add(
				"squad",
				if st.room then l.lists.rooms[st.room] elseif st.at then l.points[st.at] else l.points.spawn
			)
		end
		return out
	end

	test("Mission QA: every step's spots stand on a floor every mobility pick reaches", function()
		check(least >= STAND + 3, string.format("the least free height (%.1f) clears a standing spot", least))
		for _, pick in PICKS do
			check(REACH[pick] ~= nil, pick .. ": a reach for the pick")
		end
		local world = T.world
		local n, bad = 0, {}
		for num, m in S.missions do
			if m.opening then
				continue
			end
			local onMap = Config.MapSites.on[m.layout]
			local l = if onMap
				then MapSites.layout(Config, world, m.layout)
				else PocketLayout.build(Config, 1, m.layout)
			check(l ~= nil, m.id .. ": its layout builds (" .. tostring(m.layout) .. ")")
			if not l then
				continue
			end
			for _, side in { "hero", "villain" } do
				for i, st in stepsOf(m, side) do
					for _, e in spotsOf(l, st) do
						n += 1
						local tag, p = e[1], e[2]
						local name = string.format("%d %s %s step %d %s %s", num, m.id, side, i, st.kind, tag)
						if not p then
							table.insert(bad, name .. ": missing from the layout")
							continue
						end
						local f = if onMap
							then MapSites.standing(Config, world, l, p[1], p[2] + 3, p[3])
							else PocketLayout.heightAt(l, p[1], p[3])
						local gap = if f then p[2] - f else math.huge
						if gap < -0.5 then
							table.insert(bad, string.format("%s: %.1f inside a solid", name, -gap))
						elseif gap > STAND or gap > least then
							table.insert(bad, string.format("%s: %.1f over its floor", name, gap))
						end
					end
				end
			end
		end
		check(n > 300, "every step's spots checked (" .. n .. ")")
		check(#bad == 0, #bad .. " spots out of reach: " .. (bad[1] or ""))
	end)

	test("Mission QA: the fixed squads and the waves stay under the cap, solo and in a squad of 3", function()
		local cap = S.waveCap
		for _, heroes in { 1, 3 } do
			local most = cap.alive + cap.perHero * (heroes - 1)
			-- waves every tick, nobody beaten: the run never goes past its cap
			local alive = 0
			for _ = 1, 60 do
				alive += MissionRules.waveRoom(cap, alive, heroes, 5)
			end
			check(
				alive <= most,
				string.format("%d heroes: %d waves' robots up (cap %d)", heroes, alive, most)
			)
		end
		local most3 = cap.alive + cap.perHero * 2
		for _, m in S.missions do
			if m.opening then
				continue -- (the prologue's own robots: OpeningService)
			end
			for _, side in { "hero", "villain" } do
				for i, st in stepsOf(m, side) do
					local fixed = 0
					if st.kind == "defeat" then
						for _, r in st.squads do
							fixed += r[2]
						end
					elseif st.kind == "boss" and st.adds then
						fixed = st.adds[2] + 1
					elseif st.kind == "break" and st.guards then
						fixed = st.guards[2] * (st.points or 1)
					end
					check(
						fixed <= most3,
						string.format("%s %s step %d: %d fixed robots (cap %d)", m.id, side, i, fixed, most3)
					)
				end
			end
		end
	end)

	-- the walks (on the built place)
	local function floorOf(W: any, p: any): number?
		if W.pocketL then
			return W.PocketLayout.heightAt(W.pocketL, p.X, p.Z)
		elseif W.siteL then
			return W.MapSites.standing(W.Config, W.world, W.siteL, p.X, p.Y + 3, p.Z)
		end
		return nil
	end

	local function walkCheck(name: string, r: any, pick: string)
		check(r.stuck == nil, name .. ": " .. tostring(r.stuck))
		check(r.finished, name .. ": the result card comes")
		check(r.home, name .. ": the party goes home")
		check(#r.errors == 0, name .. ": no script errors: " .. (r.errors[1] or ""))
		local worst, at = -math.huge, ""
		for _, e in r.gaps do
			if e.gap > worst then
				worst, at = e.gap, e.tag
			end
		end
		check(
			worst <= math.min(STAND, REACH[pick]),
			string.format("%s: every spot in reach for %s (worst %.1f at %s)", name, pick, worst, at)
		)
	end

	test("Mission QA: every mission ends for every mobility pick, solo and in a squad of 3", function()
		if not T.place or not W0 then
			return
		end
		local n = 0
		for num, m in S.missions do
			if m.opening then
				continue
			end
			for p, pick in PICKS do
				local side = if p % 2 == 0 then "villain" else "hero"
				local r = W0.walk(num, side, 1, 1, nil, nil, { mobility = pick })
				walkCheck(string.format("%s %s solo (%s)", m.id, side, pick), r, pick)
				n += 1
			end
			-- a squad of 3, both sides in one run (each side its own track)
			local pick = PICKS[num % #PICKS + 1]
			local r = W0.walk(num, "hero", 2, 2, nil, nil, { mobility = pick, mates = { "villain", "hero" } })
			walkCheck(string.format("%s squad of 3 (%s)", m.id, pick), r, pick)
			local run0 = nil
			for _, e in r.log do
				if e.name == "MissionResult" then
					run0 = (run0 or 0) + 1
				end
			end
			check(
				(run0 or 0) >= 3,
				m.id .. " squad: all three get the result card (" .. tostring(run0) .. ")"
			)
			n += 1
		end
		check(n >= 100, "every mission walked for every pick (" .. n .. ")")
	end)

	test("Mission QA: every mission ends on Heroic in a squad of 3", function()
		if not T.place or not W0 then
			return
		end
		for num, m in S.missions do
			if not m.opening then
				local pick = PICKS[(num + 2) % #PICKS + 1]
				local r = W0.walk(
					num,
					"villain",
					1,
					2,
					nil,
					true,
					{ mobility = pick, mates = { "hero", "villain" } }
				)
				walkCheck(string.format("Heroic %s squad of 3 (%s)", m.id, pick), r, pick)
				check(r.result ~= nil and r.result.heroic == true, m.id .. ": a Heroic result card")
			end
		end
	end)

	test("Mission QA: a fake cracked in the air comes down so a hero without Flight can film it", function()
		if not T.place or not W0 then
			return
		end
		for num, m in S.missions do
			local keeps = false
			for _, side in { "hero", "villain" } do
				for _, st in stepsOf(m, side) do
					keeps = keeps or st.keepFake == true
				end
			end
			if keeps then
				for _, side in { "hero", "villain" } do
					for _, pick in { "speed", "acrobat" } do
						local r = W0.walk(num, side, 1, 1, nil, nil, { mobility = pick, airFake = true })
						walkCheck(
							string.format("%s %s with the fake in the air (%s)", m.id, side, pick),
							r,
							pick
						)
					end
				end
			end
		end
	end)

	-- a run entered by hand (the walker's world), for the failsafe checks
	local function enterRun(num: number, sides: { string }, pick: string): (any, any, any)
		local W = W0.boot()
		local m = S.missions[num]
		local players = {}
		for i, side in sides do
			local p, story = W0.newPlayer(W, side, m.minLevel + 2)
			p.Name, p.UserId = "QA" .. i, i
			W.heroes[p].id = i
			W.heroes[p].mobility = pick
			story.opening = true
			for k = 1, num - 1 do
				W.StoryPlan.clear(story, k)
			end
			table.insert(players, p)
		end
		local lead = players[1]
		W.Mission.partyOf = function()
			return { table.unpack(players, 2) }
		end
		local ok, why = W.Mission.enter(lead, num)
		check(ok, m.id .. ": entered (" .. tostring(why) .. ")")
		for _ = 1, 20 do
			W.run(0.1)
		end
		return W, lead, players
	end

	local function stageOf(num: number, side: string, kind: string): number
		for i, st in S.missions[num][side] do
			if st.kind == kind then
				return i
			end
		end
		return 0
	end

	test(
		"Mission QA: a robot out of reach comes back down beside the hero (not when the hero flies)",
		function()
			if not T.place or not W0 then
				return
			end
			local num = 2 -- the Safehouse's scanner drones (a pocket)
			for _, pick in { "speed", "flight" } do
				local W, lead = enterRun(num, { "hero" }, pick)
				W.Mission.jumpStage(lead, stageOf(num, "hero", "defeat"))
				W.run(0.1)
				local run = W.Mission.runOf(lead)
				local track = run and run.tracks.hero
				local id = track and next(track.enemies)
				check(id ~= nil, pick .. ": the squad is up")
				if not id then
					continue
				end
				local e = W.Enemy.get(id)
				local hero = W.heroes[lead]
				e.x, e.z = hero.pos.X + 30, hero.pos.Z
				local base = PocketLayout.heightAt(W.pocketL, e.x, e.z)
				e.y = base + 40
				for _ = 1, (F.after + 3) * 10 do
					W.run(0.1)
				end
				local f = floorOf(W, roblox.Vector3.new(e.x, e.y, e.z)) or base
				if pick == "flight" then
					check(
						e.y - f > 30,
						"a party that flies: the robot is left where it is (" .. (e.y - f) .. ")"
					)
				else
					check(
						e.y - f <= 6,
						string.format("%s: it came down (%.1f over its floor)", pick, e.y - f)
					)
					local d = math.sqrt((e.x - hero.pos.X) ^ 2 + (e.z - hero.pos.Z) ^ 2)
					check(d <= 12, string.format("%s: beside the hero (%.1f studs)", pick, d))
				end
				check(#W.errors == 0, pick .. ": no script errors: " .. (W.errors[1] or ""))
			end
			-- the rule itself
			check(MissionRules.outOfReach(F, F.high + 1, 0, false), "high with no flyer: out of reach")
			check(not MissionRules.outOfReach(F, F.high + 1, 0, true), "high with a flyer: in reach")
			check(MissionRules.outOfReach(F, -F.below - 1, 0, true), "under the floor: out of reach")
			check(MissionRules.outOfReach(F, 0, F.far + 1, true), "far from everyone: out of reach")
			check(not MissionRules.outOfReach(F, 3, 30, false), "on the floor nearby: in reach")
		end
	)

	test("Mission QA: a step stuck with no progress offers SKIP AHEAD, and SKIP AHEAD moves on", function()
		if not T.place or not W0 then
			return
		end
		local num = 2
		local W, lead = enterRun(num, { "hero" }, "speed")
		local stage = stageOf(num, "hero", "reach")
		W.Mission.jumpStage(lead, stage)
		W.run(0.1)
		local run = W.Mission.runOf(lead)
		local function toasts(id: string): number
			local c = 0
			for _, e in W.log do
				if e.name == "Toast" and e.player == lead and type(e.data) == "table" and e.data.id == id then
					c += 1
				end
			end
			return c
		end
		-- too soon: refused, with words on screen
		W.handlers.MissionSkipAhead(lead)
		W.run(0.1)
		check(run.stage == stage, "too soon: no skip")
		check(toasts("missionRefused") >= 1, "too soon: a toast says why")
		for _ = 1, (F.stall + 5) * 10 do
			W.run(0.1)
		end
		check(run.stage == stage, "the hero never went: still on the step")
		check(
			toasts("missionStall") == 1,
			"one toast points at SKIP AHEAD (" .. toasts("missionStall") .. ")"
		)
		local flagged = false
		for _, e in W.log do
			if e.name == "MissionState" and e.player == lead and type(e.data) == "table" and e.data.skip then
				flagged = flagged or e.data.step == stage
			end
		end
		check(flagged, "the tracker shows SKIP AHEAD")
		W.handlers.MissionSkipAhead(lead)
		for _ = 1, 5 do
			W.run(0.1)
		end
		check(run.stage > stage, "SKIP AHEAD moves on (" .. run.stage .. ")")
		check(toasts("missionSkipped") == 1, "and says so")
		check(#W.errors == 0, "no script errors: " .. (W.errors[1] or ""))
		-- the rule: a camera beat never offers it
		check(not MissionRules.stalled(F, "scene", F.stall * 10), "a camera beat ends on its clock")
		check(MissionRules.stalled(F, "boss", F.stall), "a boss nobody can hurt does")
		check(not MissionRules.stalled(F, "boss", F.stall - 1), "not before its time")
	end)

	test("Mission QA: a mixed squad's waves stay under one run-wide cap", function()
		if not T.place or not W0 then
			return
		end
		-- Framed's bridge: the Vigil holds rings under waves while the Syndicate loots trucks under guards
		local num = 3
		local stage = stageOf(num, "hero", "hold")
		check(S.missions[num].villain[stage].kind == "break", "a two-track stage")
		local W, lead, players = enterRun(num, { "hero", "villain" }, "leap")
		W.Mission.jumpStage(lead, stage)
		local cap = S.waveCap
		local most = cap.alive + cap.perHero * (#players - 1)
		local fixed = 0
		local vst = S.missions[num].villain[stage]
		if vst.guards then
			fixed = vst.guards[2] * (vst.points or 1)
		end
		local top = 0
		for _ = 1, 1500 do
			W.run(0.1)
			local n = 0
			for _, e in W.enemies do
				if e.alive then
					n += 1
				end
			end
			top = math.max(top, n)
		end
		check(
			top <= math.max(most, fixed),
			string.format("at most %d robots up (got %d; %d fixed guards)", math.max(most, fixed), top, fixed)
		)
		check(#W.errors == 0, "no script errors: " .. (W.errors[1] or ""))
	end)

	test("Mission QA: every located step sends a marker; Hero Hall's gatekeepers' at their gates", function()
		if not T.place or not W0 then
			return
		end
		local LOCATED = {
			reach = 1,
			boss = 1,
			warframe = 1,
			fake = 1,
			twin = 1,
			chase = 1,
			talk = 1,
			find = 1,
			carry = 1,
		}
		for num, m in S.missions do
			if m.opening then
				continue
			end
			for _, side in { "hero", "villain" } do
				local r = W0.walk(num, side, 1, 1, nil, nil, { mobility = "swing" })
				local seen, sent = {}, {}
				local lay = nil
				for l in r.layouts or {} do
					lay = l
				end
				for _, e in r.log do
					local d = e.data
					if
						e.name == "MissionState"
						and e.player == r.player
						and type(d) == "table"
						and d.kind
					then
						local key = d.step .. ":" .. d.kind
						seen[key] = true
						if d.target then
							sent[key] = d.target
						end
					end
				end
				for key in seen do
					local kind = string.match(key, ":(%a+)$")
					if LOCATED[kind] then
						check(sent[key] ~= nil, string.format("%s %s step %s: a marker", m.id, side, key))
					end
				end
				if m.id == "HeroHall" and lay then
					for i, st in m[side] do
						local t = sent[i .. ":boss"]
						local p = st.kind == "boss" and lay.points[st.at or "boss"]
						if p and t then
							local d = math.sqrt((t[1] - p[1]) ^ 2 + (t[3] - p[3]) ^ 2)
							check(
								d <= 30,
								string.format("%s step %d: the marker at its gate (%.0f off)", side, i, d)
							)
						end
					end
				end
			end
		end
	end)

	test(
		"Mission QA: side quests: street race rings, known pockets, every kind run, every refusal has words",
		function()
			local SQ = Config.SideQuests
			local svc = fs.readFile("src/server/Services/SideQuestService.luau")
			local toasts = fs.readFile("src/client/Ui/Toasts.luau")
			local kinds, races, pockets = {}, 0, 0
			for _, chain in SQ.chains do
				for _, step in chain.steps do
					for _, side in { "hero", "villain", "both" } do
						local st = step[side] or (side == "both" and step.kind and step) or nil
						if type(st) == "table" and st.kind then
							kinds[st.kind] = true
							if st.kind == "pocket" then
								pockets += 1
								check(
									PocketLayout.known(st.layout),
									chain.id .. ": its pocket layout is built (" .. tostring(st.layout) .. ")"
								)
							elseif st.kind == "race" and not st.course then
								races += 1
							end
						end
					end
				end
			end
			check(
				pockets > 0 and races > 0,
				string.format("pockets (%d) and street races (%d) found", pockets, races)
			)
			for k in kinds do
				check(
					string.find(svc, 'k == "' .. k .. '"', 1, true) ~= nil,
					"SideQuestService runs the step kind " .. k
				)
			end
			-- street race rings: on the street at raceLift, reachable by every pick, from many starts on the real city
			local world = T.world
			local rng = Rng.new(7)
			local n, worst = 0, -math.huge
			for i = 1, 40 do
				local x, z = math.cos(i) * 40 * i, math.sin(i * 1.7) * 30 * i
				local rings = SideQuestSites.raceRings(Config, world, x, z, 4, 60, SQ.raceLift, rng)
				check(#rings >= 1, "a race always has a ring")
				for _, q in rings do
					n += 1
					local f = MapSites.standing(Config, world, { boxes = {} }, q[1], q[2], q[3]) or q[2]
					worst = math.max(worst, q[2] - f)
				end
			end
			check(n > 40, "rings checked (" .. n .. ")")
			check(
				worst <= least and worst <= 8,
				string.format("every ring within %.1f of the street (worst %.1f)", least, worst)
			)
			check(not string.find(svc, "gy() + 30 + (i % 3) * 18", 1, true), "no ring in the open air")
			-- every refusal a mission or side quest sends has its words on screen
			local reasons = {}
			for _, path in
				{
					"src/server/Services/MissionService.luau",
					"src/server/Services/SideQuestService.luau",
					"src/server/Services/TaskForceService.luau",
				}
			do
				local src = fs.readFile(path)
				for r in string.gmatch(src, 'return false, "(%w+)"') do
					reasons[r] = true
				end
				for r in string.gmatch(src, 'reason = "(%w+)"') do
					reasons[r] = true
				end
			end
			reasons.error = true
			for r in reasons do
				check(
					string.find(toasts, "\t" .. r .. ' = "', 1, true) ~= nil,
					"the refusal " .. r .. " has words on screen"
				)
			end
			for _, id in { "missionStall", "missionSkipped", "missionBack" } do
				check(
					string.find(toasts, 'id == "' .. id .. '"', 1, true) ~= nil,
					"the toast " .. id .. " has words"
				)
			end
		end
	)

	-------------------------------------------------------------------------------------------------------------
	-- Side quest failsafes (missions lane 2026-11-23): the same protection as the story missions for every chain in
	-- Config.SideQuests (Gale Warning, Lane B's district chains, every other), on the real SideQuestService and
	-- MissionService (the walker with { sideQuests = true }). ONLY="Mission QA: side quest" runs just these.
	-------------------------------------------------------------------------------------------------------------
	local SQ = Config.SideQuests
	local SQPlan = require("../src/shared/SideQuestPlan")
	local FAIL = table.clone(F)
	FAIL.noSkip = SQ.failsafe.noSkip

	-- the sides a chain is played by (a line for one side only: that side)
	local function sidesOf(chain: any): { string }
		local only = chain.unlock and chain.unlock.side
		return if only then { only } else { "hero", "villain" }
	end

	-- a squad on side quests: one hero per side, squadmates, standing together
	local function sqSquad(sides: { string }, pick: string): (any, { any })
		local W = W0.boot({ sideQuests = true })
		local players = {}
		for i, side in sides do
			local p, story = W0.newPlayer(W, side, 40)
			p.Name, p.UserId = "SQ" .. i, i
			W.heroes[p].id = i
			W.heroes[p].mobility = pick
			story.opening = true
			table.insert(players, p)
		end
		W.squad = players
		return W, players
	end

	local function toastsOf(W: any, player: any, id: string): { any }
		local out = {}
		for _, e in W.log do
			if e.name == "Toast" and e.player == player and type(e.data) == "table" and e.data.id == id then
				table.insert(out, e.data)
			end
		end
		return out
	end

	-- every member on (chain, idx), the group built, everyone at `at` (or the group's home)
	local function onStep(W: any, players: { any }, chain: any, idx: number, at: any?): any
		for _, p in players do
			W.SideQuestPlan.jump(W.Story.char(p), chain, idx)
		end
		for _ = 1, 2 do
			for _, p in players do
				W.Story.changed(p)
				W.run(0.2)
			end
		end
		local g = nil
		for _, p in players do
			g = g or W.SideQuest._groupOf(p)
		end
		if g and at then
			for _, p in players do
				W.heroes[p].pos = at(g)
			end
		end
		return g
	end

	local function goalOf(W: any, p: any): any
		local g = W.SideQuest._groupOf(p)
		local side = g and g.members[p]
		return g and side and g.goals[W.SideQuestPlan.keyFor(g.step, side)], g
	end

	test(
		"Mission QA: side quest rules: every chain's steps may be skipped, a skipped finale pays the step rate",
		function()
			local n, chains, named = 0, 0, {}
			for _, chain in SQ.chains do
				chains += 1
				named[chain.id] = true
				for idx, step in chain.steps do
					for _, side in sidesOf(chain) do
						local st = SQPlan.goal(step, side)
						if st then
							n += 1
							check(
								MissionRules.stalled(FAIL, st.kind, FAIL.stall) == not FAIL.noSkip[st.kind],
								string.format(
									"%s step %d %s (%s): SKIP AHEAD once stuck",
									chain.id,
									idx,
									side,
									st.kind
								)
							)
							check(
								not MissionRules.stalled(FAIL, st.kind, FAIL.stall - 1),
								chain.id .. ": not before failsafe.stall"
							)
						end
					end
				end
				local level = 30
				local full = { SQPlan.payFor(Config, chain, level, true, true, false) }
				local skip = { SQPlan.payFor(Config, chain, level, true, true, true) }
				local sc, sr = SQPlan.stepPay(Config, level, false)
				local fc = SQPlan.stepPay(Config, level, true)
				local cc = SQPlan.chainPay(Config, chain, level)
				check(
					full[1] == fc and full[3] == cc,
					chain.id .. ": a finale played pays the finale rate and the share"
				)
				check(
					skip[1] == sc and skip[2] == sr and skip[3] == 0 and skip[4] == 0,
					chain.id .. ": a skipped finale pays the step rate, no share"
				)
				check(skip[1] <= full[1], chain.id .. ": never more than playing it")
			end
			for _, id in { "GaleWarning", "CurfewBell", "IronTide" } do
				check(named[id] == true, id .. " is among the chains covered")
			end
			check(FAIL.noSkip.choice and FAIL.noSkip.scene, "never on a choice or a scene")
			check(n > chains * 5, string.format("%d chains, %d side goals checked", chains, n))
			-- every pick: only Flight makes height alone in reach; under the sea (canFly) height never counts
			for _, pick in PICKS do
				local fly = pick == "flight"
				check(
					MissionRules.outOfReach(FAIL, FAIL.high + 1, 0, fly) == not fly,
					pick
						.. ": a robot high over its floor is "
						.. (if fly then "in" else "out of")
						.. " reach"
				)
			end
			-- the wiring: remote, handler, tracker flag, button (a Kit.button: touch, mouse and pad), words
			local R = require("../src/shared/Remotes")
			check(R.SideQuestSkipAhead and R.SideQuestSkipAhead.dir == "C2S", "the SideQuestSkipAhead remote")
			local hud = fs.readFile("src/client/Ui/StoryHud.luau")
			check(
				string.find(hud, "StoryClient.questSkipAhead", 1, true) ~= nil,
				"the quest tracker's SKIP AHEAD button"
			)
			check(string.find(hud, "q.skip == true", 1, true) ~= nil, "shown only while the step is stuck")
			local toasts = fs.readFile("src/client/Ui/Toasts.luau")
			for _, id in { "sqStall", "sqSkipped" } do
				check(
					string.find(toasts, 'id == "' .. id .. '"', 1, true) ~= nil,
					"the toast " .. id .. " has words"
				)
			end
			check(string.find(toasts, '\tnoSkip = "', 1, true) ~= nil, "a refused SKIP AHEAD says why")
		end
	)

	-- (2026-11-26, Lane B: one test per run of 12 chains, so SHARD=k/N spreads the walk, about 12 s a chain;
	-- as one test the 60 chains outran the shard's time limit)
	local WALK_GROUP = 6 -- (2026-11-26) 6 chains a test, so no shard runs past the 900 s watchdog under load
	for from = 1, #SQ.chains, WALK_GROUP do
		local to = math.min(from + WALK_GROUP - 1, #SQ.chains)
		test(
			string.format(
				"Mission QA: side quest SKIP AHEAD: every chain walked step by step when stuck, both sides together (chains %d-%d)",
				from,
				to
			),
			function()
				if not T.place or not W0 then
					return
				end
				for ci = from, to do
					local chain = SQ.chains[ci]
					local pick = PICKS[(ci - 1) % #PICKS + 1]
					local sides = sidesOf(chain)
					local W, players = sqSquad(sides, pick)
					local away = function(g)
						return g.home + roblox.Vector3.new(0, 0, 1500) -- off the step's spots: nothing moves on its own
					end
					local finished = false
					for idx = 1, #chain.steps do
						local g = onStep(W, players, chain, idx, away)
						check(
							g ~= nil and g.idx == idx,
							string.format("%s step %d: the group is up", chain.id, idx)
						)
						if not g then
							break
						end
						local members = {}
						for _, p in players do
							if g.members[p] then
								table.insert(members, p)
							end
							-- (a giverless chain's home is where the hero stood: a pocket's ring there took them in; out again)
							if W.Mission.runOf(p) then
								W.Mission.leave(p)
								W.run(1)
								W.heroes[p].pos = away(g)
							end
						end
						W.run(1)
						-- too soon: refused, with words
						local refusedBefore = #toastsOf(W, members[1], "sqLocked")
						W.handlers.SideQuestSkipAhead(members[1])
						check(
							#toastsOf(W, members[1], "sqLocked") == refusedBefore + 1,
							chain.id .. ": too soon is refused"
						)
						for _ = 1, FAIL.stall + 3 do
							W.run(1)
						end
						for _, p in members do
							local goal = goalOf(W, p)
							check(
								goal ~= nil and (goal.stalled == true or goal.done),
								string.format(
									"%s step %d %s (%s): stuck",
									chain.id,
									idx,
									p.Name,
									goal and goal.st.kind or "?"
								)
							)
							local flagged = false
							for _, e in W.log do
								if
									e.name == "SideQuestState"
									and e.player == p
									and type(e.data) == "table"
								then
									flagged = flagged or (e.data.skip == true and e.data.step == idx)
								end
							end
							check(
								flagged,
								string.format("%s step %d: the tracker shows SKIP AHEAD", chain.id, idx)
							)
						end
						local stalls = {}
						for _, p in members do
							stalls[p] = #toastsOf(W, p, "sqStall")
						end
						-- each side presses (a shared goal: the first press moves both)
						for _, p in members do
							local goal = goalOf(W, p)
							if goal and not goal.done then
								W.handlers.SideQuestSkipAhead(p)
							end
						end
						W.run(0.5)
						for _, p in members do
							check(#toastsOf(W, p, "sqSkipped") >= idx, chain.id .. ": SKIP AHEAD says so")
							local c = W.Story.char(p)
							local at = W.SideQuestPlan.stepOf(c, chain)
							if idx < #chain.steps then
								check(
									at == idx + 1,
									string.format(
										"%s step %d: %s moves on (%s)",
										chain.id,
										idx,
										p.Name,
										tostring(at)
									)
								)
							else
								local done = toastsOf(W, p, "sqDone")
								local got = done[#done]
								local level = W.heroes[p].level
								local sc = SQPlan.stepPay(Config, level, false)
								check(
									got ~= nil,
									chain.id .. ": the skipped finale finishes the chain for " .. p.Name
								)
								check(
									got ~= nil and got.credits == sc,
									string.format(
										"%s: a skipped finale pays the step rate (%s, want %d)",
										chain.id,
										tostring(got and got.credits),
										sc
									)
								)
								finished = got ~= nil
							end
						end
						W.run(SQ.gap + 0.5)
					end
					check(finished, chain.id .. ": walked to its end with SKIP AHEAD")
					check(#W.errors == 0, chain.id .. ": no script errors: " .. (W.errors[1] or ""))
				end
			end
		)
	end

	-- (2026-11-26, Lane B: one test per mobility pick, so SHARD=k/N spreads the walk; as one test every chain
	-- times every pick took about 9 minutes, past a shard's 900 s limit)
	-- (2026-11-26) each pick in halves of the chains, so no shard runs past the 900 s watchdog under load
	local HALF = math.ceil(#SQ.chains / 2)
	for _, half in { { 1, HALF }, { HALF + 1, #SQ.chains } } do
		for _, pick in PICKS do
			test(
				string.format(
					"Mission QA: side quest robots and runners out of reach come back down, every chain and pick (%s, chains %d-%d)",
					pick,
					half[1],
					half[2]
				),
				function()
					if not T.place or not W0 then
						return
					end
					local ROBOTS = { fight = true, finale = true, chase = true, photo = true }
					local fly = pick == "flight"
					local W, n = nil, 0
					for ci = half[1], half[2] do
						local chain = SQ.chains[ci]
						local side = sidesOf(chain)[1]
						for idx, step in chain.steps do
							local st = SQPlan.goal(step, side)
							if not st or not ROBOTS[st.kind] then
								continue
							end
							if not W or n >= 25 then
								W, n = sqSquad({ side }, pick), 0 -- a fresh server now and then (the walker's memory)
							end
							n += 1
							local p = W.squad[1]
							W.rayHit = { Instance = true } -- (no photos taken: the photo bots stay put)
							W.heroes[p].side = side
							local g = onStep(W, { p }, chain, idx)
							local goal = goalOf(W, p)
							local name = string.format("%s %s step %d %s", pick, chain.id, idx, st.kind)
							if not g or not goal then
								check(false, name .. ": the group is up")
								continue
							end
							W.run(0.5) -- the finale's villain steps out
							local c = goal.chase
							local id = if c then c.id elseif goal.boss then goal.boss else next(goal.enemies)
							local e = id and W.Enemy.get(id)
							check(e ~= nil, name .. ": a robot to reach")
							if not e then
								continue
							end
							-- (scene actors, 2026-11-23: a finale's villain stands held for its scene first, then fights)
							for _ = 1, 60 do
								if not e.held then
									break
								end
								W.run(1)
							end
							check(not e.held, name .. ": the villain's scene hold ends")
							local spot = goal.bossAt
								or (c and roblox.Vector3.new(c.path[1][1], c.path[1][2], c.path[1][3]))
								or goal.target
								or g.home
							W.heroes[p].pos = spot
							local floor = spot.Y - 3
							local heightAt = W.Enemy.heightAt
							local oldPath = c and c.path
							if c then
								-- the runner up on a ledge nobody without Flight climbs (its path keeps it there)
								W.Enemy.heightAt = function()
									return floor - 60
								end
							else
								W.Enemy.heightAt = function()
									return floor
								end
								e.x, e.z = spot.X + 30, spot.Z
								e.y = floor + 2 + 40
							end
							for _ = 1, FAIL.after + 3 do
								W.run(1)
							end
							W.Enemy.heightAt = heightAt
							local d = math.sqrt((e.x - spot.X) ^ 2 + (e.z - spot.Z) ^ 2)
							-- (under the sea everyone swims: height alone never takes a robot out of reach)
							local high = fly or goal.deep == true
							if c then
								if high then
									check(
										c.path == oldPath,
										name .. ": a party that flies: the runner keeps its run"
									)
								else
									check(c.path ~= oldPath, name .. ": a fresh run for the runner")
									check(
										d <= 80,
										string.format("%s: the runner beside the hero (%.0f studs)", name, d)
									)
								end
							elseif high then
								check(
									e.y - floor > 30,
									name .. ": a party that flies or swims: left where it is"
								)
							else
								check(
									e.y - floor <= 6,
									string.format("%s: it came down (%.1f over)", name, e.y - floor)
								)
								check(d <= 12, string.format("%s: beside the hero (%.1f studs)", name, d))
							end
							check(#W.errors == 0, name .. ": no script errors: " .. (W.errors[1] or ""))
						end
					end
				end
			)
		end
	end

	test(
		"Mission QA: side quest pockets: a hero who falls out is put back, every pocket, both sides",
		function()
			if not T.place or not W0 then
				return
			end
			local n = 0
			for _, chain in SQ.chains do
				for idx, step in chain.steps do
					local sides = {}
					for _, side in sidesOf(chain) do
						local st = SQPlan.goal(step, side)
						-- (a pocket on the map, like the arena, is open city: a hero may roam it; sealed pockets only)
						if st and st.kind == "pocket" and not Config.MapSites.on[st.layout] then
							table.insert(sides, side)
						end
					end
					if #sides == 0 then
						continue
					end
					local W, players = sqSquad(sides, PICKS[(idx - 1) % #PICKS + 1])
					onStep(W, players, chain, idx)
					for _, p in players do
						local goal = goalOf(W, p)
						if goal and goal.target then
							W.heroes[p].pos = goal.target
						end
					end
					for _ = 1, 30 do
						W.run(0.2)
					end
					for _, p in players do
						n += 1
						local name = string.format("%s step %d %s", chain.id, idx, W.heroes[p].side)
						local run = W.Mission.runOf(p)
						check(run ~= nil, name .. ": into the pocket")
						if not run then
							continue
						end
						local l = run.layout
						for _ = 1, 50 do
							W.run(0.2)
						end
						local hero = W.heroes[p]
						local before = hero.placed or 0
						hero.pos = roblox.Vector3.new(hero.pos.X, l.floorY - F.lost - 50, hero.pos.Z)
						for _ = 1, 15 do
							W.run(0.2)
						end
						check((hero.placed or 0) > before, name .. ": put back")
						check(
							hero.pos.Y > l.floorY - 10,
							string.format("%s: on its floor (%.0f)", name, hero.pos.Y - l.floorY)
						)
						check(#toastsOf(W, p, "missionBack") >= 1, name .. ": and told so")
						-- the side quest's own clock waits while its member is in the pocket (the run has its own)
						local goal = goalOf(W, p)
						for _ = 1, FAIL.stall + 3 do
							W.run(1)
						end
						check(
							goal == nil or not goal.stalled,
							name .. ": no side quest SKIP AHEAD over a pocket run"
						)
					end
					check(#W.errors == 0, chain.id .. ": no script errors: " .. (W.errors[1] or ""))
				end
			end
			check(n > 0, "pockets walked (" .. n .. ")")
		end
	)

	test("Mission QA: set pieces next to the hero are sized like what they are", function()
		local function size(look: string): { number }
			local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
			for _, mm in StoryArtKit.meshes(Config, look) do
				for k = 1, 3 do
					lo[k] = math.min(lo[k], mm.offset[k] - mm.size[k] / 2)
					hi[k] = math.max(hi[k], mm.offset[k] + mm.size[k] / 2)
				end
			end
			local s = StoryArtKit.scale(look)
			return { (hi[1] - lo[1]) * s, (hi[2] - lo[2]) * s, (hi[3] - lo[3]) * s }
		end
		local van = size("StoryVan")
		local long = math.max(van[1], van[3])
		check(long >= 14 and long <= 19, string.format("the armored van is car-sized: %.1f long (~16)", long))
		check(
			van[2] >= HERO and van[2] <= HERO * 2,
			string.format("the van stands over the hero, under twice his height (%.1f)", van[2])
		)
		local train = size("StoryTrain")
		check(math.max(train[1], train[3]) >= 20, "the runaway train is longer than a van")
		for _, look in { "StoryCrate", "StoryRelay", "StoryScreen" } do
			local s = size(look)
			check(
				s[2] >= HERO * 0.5 and s[2] <= HERO * 2,
				string.format("%s is hero-scaled (%.1f tall)", look, s[2])
			)
		end
	end)
end
