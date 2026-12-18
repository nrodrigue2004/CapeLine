-- The fifth polish pass (2026-11-23; nate: "lacks so much polish", "dialogue isnt synced"): playing together. One
-- test per rough edge fixed in story missions and side quests with 2-4 heroes, their scenes, the shared world
-- (incidents, the world boss, control points), robot and boss targeting with several heroes, the fourth pass's
-- leftover (a walking world boss on sloped ground) and the network cost of the tracker. The list is
-- notes/Polish Pass.md ("Fifth pass"). Called from tests/run.luau:
--   require("./polish_pass5_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 5" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local StoryPlan = require("../src/shared/StoryPlan")
	local MissionRules = require("../src/shared/MissionRules")
	local EnemySim = require("../src/shared/EnemySim")
	local BossSim = require("../src/shared/BossSim")
	local ControlRules = require("../src/shared/ControlRules")
	local Rng = require("../src/shared/Rng")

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
	local MS = "src/server/Services/MissionService.luau"
	local SQS = "src/server/Services/SideQuestService.luau"
	local HUD = "src/client/Ui/StoryHud.luau"

	local function hero(id: number, x: number, z: number): any
		return { id = id, x = x, y = 3, z = z, alive = true, lx = 0, lz = 1 }
	end
	local function run(sim: any, heroes: { any }, t0: number, seconds: number): number
		local t = t0
		while t < t0 + seconds do
			t += 1 / 30
			EnemySim.step(sim, t, heroes)
			EnemySim.drainEvents(sim)
		end
		return t
	end
	local function on(list: { any }, id: number): number
		local n = 0
		for _, e in list do
			if e.alive and e.target == id then
				n += 1
			end
		end
		return n
	end

	---------------------------------------------------------------------------
	-- Scenes and dialogue
	---------------------------------------------------------------------------

	test(
		"Polish pass 5 #1 #2: every mission camera beat's lines get their reading time, and the beat fits them",
		function()
			local S = Config.Story
			local beats, grown, most = 0, 0, 0
			for num, m in S.missions do
				for _, side in { "hero", "villain" } do
					for i, st in m[side] or {} do
						if st.kind == "scene" then
							beats += 1
							local len = StoryPlan.sceneSeconds(Config, st)
							check(
								len >= st.seconds,
								string.format("M%d %s %d: never shorter than its seconds", num, side, i)
							)
							if len > st.seconds then
								grown += 1
							end
							most = math.max(most, len - st.seconds)
							for o = 0, 2 do
								local picks = table.create(S.saveRoom.choices, o)
								local lines, own = StoryPlan.sceneTimed(Config, st, side, picks)
								check(own <= len + 1e-6, "the server's beat covers this hero's lines")
								for k, l in lines do
									local nxt = lines[k + 1]
									local endAt = if nxt then nxt.at else len
									check(
										endAt - l.at >= StoryPlan.readTime(Config, l.text) - 1e-6,
										string.format(
											"M%d %s %d line %d: up for its reading time",
											num,
											side,
											i,
											k
										)
									)
								end
							end
						end
					end
				end
			end
			print(string.format("  %d camera beats, %d lengthened (at most +%.1f s)", beats, grown, most))
			check(beats > 20 and grown > 0, "the sweep covered the acts")
			check(most <= 14, "no beat runs on more than 14 s past its seconds")
			check(has(MS, "StoryPlan.sceneSeconds(Config, st)"), "the server's beat is that long")
			check(has(MS, "out.seconds = track.need"), "and says so to the devices")
			check(
				has(HUD, "StoryPlan.sceneTimed(Config, st, side, choices)"),
				"the subtitles use the timed lines"
			)
			check(
				has("src/client/Fx/StoryFx.luau", "tonumber(m.seconds) or st.seconds"),
				"the shot runs the beat's length"
			)
		end
	)

	test(
		"Polish pass 5 #3: a mission step's clock moves only on a real drift, not on every packet's jitter",
		function()
			local SC = "src/client/Controllers/StoryClient.luau"
			check(has(SC, "StoryClient.MISSION_DRIFT = 0.25"), "the drift allowance")
			check(
				has(SC, "math.abs(at - StoryClient.missionAt) > StoryClient.MISSION_DRIFT"),
				"moved only past it"
			)
			check(has(SC, "was.step ~= m.step"), "a new step always sets it")
		end
	)

	test("Polish pass 5 #4: the tracker state goes to a member when it changes, not every 0.5 s", function()
		local a =
			{ num = 3, step = 2, kind = "hold", have = 1.5, t = 4.2, points = { { 1, 2, 3 } }, held = { 1 } }
		local b = table.clone(a)
		b.t = 4.7
		check(MissionRules.packetKey(a) == MissionRules.packetKey(b), "the clock alone is no change")
		local c = table.clone(a)
		c.have = 2
		check(MissionRules.packetKey(a) ~= MissionRules.packetKey(c), "progress is")
		local d = table.clone(a)
		d.held = { 2 }
		check(MissionRules.packetKey(a) ~= MissionRules.packetKey(d), "a nested table's change is")
		check(has(MS, "sendTo(player, statePacket(run, player))"), "the 0.5 s loop sends only changes")
		check(has(MS, "now - last.at >= KEEP"), "with a keep-alive")
	end)

	---------------------------------------------------------------------------
	-- Missions with a party
	---------------------------------------------------------------------------

	test(
		"Polish pass 5 #5: the leader leaving hands the run to the next member (their side first)",
		function()
			local A, B, C = {}, {}, {}
			local sides = { [A] = "hero", [B] = "villain", [C] = "hero" }
			check(MissionRules.nextLead({ A, B, C }, sides, A) == C, "the leader's side first")
			check(MissionRules.nextLead({ A, B }, sides, A) == B, "else anyone")
			check(MissionRules.nextLead({ A }, sides, A) == nil, "nobody left")
			check(
				has(MS, "elseif player == run.player and not passLead(run, player) then"),
				"LEAVE passes the lead"
			)
			check(
				has(MS, "if player == run.player and not passLead(run, player) then"),
				"and a dropped leader too"
			)
		end
	)

	test(
		"Polish pass 5 #6 #7: robots' health follows the party's size; a rejoin clears the city boss bar",
		function()
			local rows = Config.Sidekick.partyHp
			local k = MissionRules.partyScale(rows, 4, 2)
			check(math.abs(k - rows[2] / rows[4]) < 1e-9 and k < 1, "four to two: down to two heroes' row")
			check(MissionRules.partyScale(rows, 2, 2) == 1, "no change")
			check(
				math.abs(MissionRules.partyScale(rows, 1, 3) * rows[1] - rows[3]) < 1e-9,
				"a rejoin scales up"
			)
			check(has(MS, "rescale(run)\n\tlastSent[player] = nil"), "a member out rescales the run")
			check(has(MS, "e.health = math.min(e.maxHealth, e.health * k)"), "each robot keeps its share")
			check(has(MS, "wf.sim.hp = math.min(wf.sim.maxHp, wf.sim.hp * k)"), "the War-Frame too")
			check(
				has(
					MS,
					'Net.fire("BossState", player, { state = BossService.STATE.idle, at = 0 })\n\t\t\trescale(run)'
				),
				"a task force rejoin drops the world boss bar and scales back up"
			)
		end
	)

	test("Polish pass 5 #8: a member is paid at the level they finish on", function()
		check(MissionRules.payLevel(12, 14) == 14, "levelled up in the pocket")
		check(MissionRules.payLevel(12, nil) == 12, "gone: the entry level")
		check(MissionRules.payLevel(12, 11) == 12, "never lower")
		check(
			has(MS, "MissionRules.payLevel(run.levels[player] or run.level, live and live.level)"),
			"pay uses it"
		)
	end)

	test(
		"Polish pass 5 #9 #10: SKIP AHEAD on a stuck choice hands the card to who pressed it; branches follow",
		function()
			check(
				has(MS, "if isMember(run, track, player) then\n\t\t\ttrack.lead = player"),
				"the presser chooses"
			)
			check(has(MS, "r.chose[track.key] = lead"), "who answered is kept")
			check(
				has(MS, "local chose = (run :: any).chose and (run :: any).chose[key]"),
				"and leads the branches"
			)
		end
	)

	test("Polish pass 5 #21: a boss's name card and finisher go to its own side only", function()
		check(has(MS, 'fireTrack(run, track, "BossAttack", ev)'), "the entrance")
		check(has(MS, "bossDown(run, enemyId, by, p, nil, t)"), "the finisher of a boss step")
		check(has(MS, "bossDown(run, track.fakeId, nil, nil, nil, track)"), "a fake's crack")
	end)

	---------------------------------------------------------------------------
	-- Side quests with a squad
	---------------------------------------------------------------------------

	test(
		"Polish pass 5 #11 #12: a squadmate joining a step under way plays its scene from the group's moment",
		function()
			check(
				has(SQS, "local late = if not fresh and goal then os.clock() - goal.startedAt else nil"),
				"the server says"
			)
			check(has(HUD, "late < CinemaPlan.length(def) - 1"), "an ended scene is not replayed")
			check(has(HUD, "t = if late > 0 then late else nil"), "a running one starts where the group is")
			check(has(HUD, "if late <= Config.Story.guides.radio.stageLate then"), "old lines stay unsaid")
			check(
				has(
					"src/client/Controllers/CinemaClient.luau",
					"scene.startedAt = os.clock() - (scene.offset or 0)"
				),
				"the player starts the clock there"
			)
		end
	)

	---------------------------------------------------------------------------
	-- Robots and bosses with several heroes
	---------------------------------------------------------------------------

	test("Polish pass 5 #13: two heroes side by side split a squad", function()
		local sim = EnemySim.new(Config)
		local list = {}
		for i = 1, 6 do
			local a = i / 6 * math.pi * 2
			local e = EnemySim.spawn(sim, "BruteBot", math.cos(a) * 30, 3, math.sin(a) * 30, 3)
			assert(e, "spawned")
			e.dmgMult = 0
			table.insert(list, e)
		end
		run(sim, { hero(1, 0, 0), hero(2, 6, 0) }, 0, 3)
		local a, b = on(list, 1), on(list, 2)
		check(a >= 2 and b >= 2, string.format("both are fought (%d and %d)", a, b))
	end)

	test("Polish pass 5 #14: chasing robots on a crowded hero move to a free one near them", function()
		local sim = EnemySim.new(Config)
		local list = {}
		for i = 1, 6 do
			local e = EnemySim.spawn(sim, "BruteBot", 35, 3, (i - 3.5) * 4, 3)
			assert(e, "spawned")
			e.dmgMult = 0
			table.insert(list, e)
		end
		local h1 = hero(1, 0, 0)
		local t = run(sim, { h1 }, 0, 0.3)
		-- (gaps125) as many as may fight one hero at once (caps.attackingOneHero: 2 since nate's Storm-style fight)
		local cap = math.min(6, Config.Enemies.caps.attackingOneHero)
		check(
			on(list, 1) >= cap,
			string.format("the first %d chase the one hero first (%d)", cap, on(list, 1))
		)
		t = run(sim, { h1, hero(2, 22, 0) }, t, 4)
		local b = on(list, 2)
		check(b >= 2, string.format("some turn to the free hero (%d)", b))
		check(on(list, 1) >= 2, "the first hero keeps some")
	end)

	test("Polish pass 5 #15: a boss turns to the hero hurting it most, and not on a scratch", function()
		local sim = EnemySim.new(Config)
		local e = EnemySim.spawn(sim, "BurglarBot", 0, 3, 0, 8)
		assert(e, "spawned")
		e.boss = true
		e.dmgMult = 0
		local heroes = { hero(1, 6, 0), hero(2, -12, 0) }
		local t = run(sim, heroes, 0, 0.5)
		check(e.target == 1, "it starts on the near hero")
		EnemySim.damage(sim, e.id, e.maxHealth * 0.005, 2, -12, 0)
		t = run(sim, heroes, t, Config.Enemies.caps.bossAggro.every + 0.5)
		check(e.target == 1, "a scratch from the other hero does not turn it")
		EnemySim.damage(sim, e.id, e.maxHealth * 0.2, 2, -12, 0)
		t = run(sim, heroes, t, Config.Enemies.caps.bossAggro.every + 0.5)
		check(e.target == 2, "the hero doing the damage draws it")
		check(EnemySim.threatKeeper(e), "a mission boss keeps threat")
		local twin = { cfg = { travel = true }, boss = true }
		check(not EnemySim.threatKeeper(twin), "an evil twin never leaves its own hero")
	end)

	test("Polish pass 5 #16 #17: a world boss's marks and homing shots go round the crowd", function()
		local list = { { id = 1 }, { id = 2 }, { id = 3 }, { id = 4 } }
		check(BossSim.rotated(list, 1)[1].id == 2 and BossSim.rotated(list, 5)[1].id == 2, "rotates by turn")
		check(#BossSim.rotated(list, 3) == 4, "nobody dropped")
		-- a real fight: eight heroes spread out; over a minute the circle and line attacks aim at more than the first few
		local sim = BossSim.new(Config, "RustjawPrime", 0, 0, 0, 1e9, 20, 0, Rng.new(5))
		sim.state = "fight"
		sim.endsAt = 1e9
		sim.lastStep = 10
		sim.nextAttack = 10
		local heroes = {}
		for i = 1, 8 do
			local a = i / 8 * math.pi * 2
			table.insert(heroes, { id = i, x = math.cos(a) * 70, y = 0, z = math.sin(a) * 70, alive = true })
		end
		local seen = {}
		local t = 10
		while t < 80 do
			t += 0.1
			for _, p in sim.pending do
				if p.shape == "circles" or p.shape == "zone" then
					for _, pt in p.points do
						for _, h in heroes do
							if math.abs(pt[1] - h.x) < 0.01 and math.abs(pt[2] - h.z) < 0.01 then
								seen[h.id] = true
							end
						end
					end
				end
			end
			BossSim.step(sim, t, heroes)
			BossSim.drain(sim)
			for _, h in heroes do
				h.alive = true
			end
		end
		local n = 0
		for _ in seen do
			n += 1
		end
		check(n >= 6, string.format("its circles found %d of 8 heroes", n))
		check(
			has("src/shared/BossSim.luau", "BossSim.rotated(heroes, sim.homingTurn - atk.count)"),
			"homing too"
		)
	end)

	test(
		"Polish pass 5 #18: the Quarry Titan walks up the quarry's terraces instead of through them",
		function()
			local cfg = Config.Boss.bosses.QuarryTitan
			check(cfg.followGround ~= nil and cfg.speed > 0, "it walks and follows the ground")
			local sim = BossSim.new(Config, "QuarryTitan", 0, 0, 0, 1e6, 20, 0, Rng.new(3))
			local s: any = sim
			s.ground = function(x: number, _z: number): number
				return if x > 10 then 30 else 0
			end
			BossSim.settle(sim, 0.1)
			check(sim.y == 0, "on the pit floor")
			sim.x = 15
			BossSim.settle(sim, 0.5)
			check(sim.y > 0 and sim.y < 30, "it climbs a terrace, not teleports (" .. sim.y .. ")")
			for _ = 1, 30 do
				BossSim.settle(sim, 0.1)
			end
			check(math.abs(sim.y - 30) < 1e-6, "and stands on it")
			sim.x = -100
			BossSim.settle(sim, 0.1)
			check(sim.y == 0, "a leap's landing sets it straight down")
			check(
				has(
					"src/server/Services/BossService.luau",
					"math.clamp(WorldMap.heightAt(world, x, z), at.Y, top)"
				),
				"BossService gives it the world's ground"
			)
		end
	)

	---------------------------------------------------------------------------
	-- The shared world and the network
	---------------------------------------------------------------------------

	test("Polish pass 5 #19: control points send only when the shown percent moves", function()
		check(not ControlRules.shownMoved(0.5, 0.5004), "a sliver")
		check(ControlRules.shownMoved(0.5, 0.52), "a percent")
		check(
			has("src/server/Services/ControlService.luau", "ControlRules.shownMoved(before, p.progress)"),
			"ControlService uses it"
		)
	end)

	test(
		"Polish pass 5 #20 #22: incident shares skip mates in a private run; boss MVPs by hero name",
		function()
			check(
				has("src/server/Services/SquadService.luau", "PhaseRules.sees(nil, mh.phase)"),
				"no share for a mate in another phase"
			)
			check(
				has(
					"src/server/Services/BossService.luau",
					'local hn = player and player:GetAttribute("HeroName")'
				),
				"the MVP names are hero names"
			)
		end
	)

	test(
		"Polish pass 5: the members are told who leads a mission now (Lane B's missionLead toast)",
		function()
			local ms = "src/server/Services/MissionService.luau"
			check(has(ms, 'Net.fire("Toast", nextOne, { id = "missionLead" })'), "the new leader is told")
			check(
				has(ms, '{ id = "missionLead", name = nextOne:GetAttribute("HeroName")'),
				"the rest hear who"
			)
			check(has("src/client/Ui/Toasts.luau", 'id == "missionLead"'), "the toast exists")
		end
	)
end
