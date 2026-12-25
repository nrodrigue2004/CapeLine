-- The fourth polish pass (2026-11-23; nate: "it lacks so much polish", robots that did not show damage, flat mission
-- bosses): enemies and bosses as the player sees them. One test per rough edge fixed in the robots' looks and deaths,
-- the world and mission bosses, the third pass's leftovers and the robot mix. The list is notes/Polish Pass.md
-- ("Fourth pass"). Called from tests/run.luau:
--   require("./polish_pass4_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 4" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local BossSim = require("../src/shared/BossSim")
	local BossMath = require("../src/shared/BossMath")
	local EnemySim = require("../src/shared/EnemySim")
	local EnemyBuffer = require("../src/shared/EnemyBuffer")
	local EnemyVariety = require("../src/shared/EnemyVariety")
	local FakeRules = require("../src/shared/FakeRules")
	local CastPlan = require("../src/shared/CastPlan")
	local AbilityRules = require("../src/shared/AbilityRules")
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
	local ER = "src/client/Controllers/EnemyRenderer.luau"
	local CC = "src/client/Controllers/CombatClient.luau"
	local CFX = "src/client/Fx/CombatFx.luau"
	local WFX = "src/client/Fx/WorldFx.luau"
	local TELE = "src/client/Fx/BossTelegraph.luau"

	-- a world boss fight already on, its first attack about to start
	local function fight(id: string): any
		local sim = BossSim.new(Config, id, 0, 0, 0, 100000, 20, 0, Rng.new(11))
		sim.state = "fight"
		sim.endsAt = 1e9
		sim.lastStep = 10
		sim.nextAttack = 10
		return sim
	end
	local function crowd(x: number, z: number): { any }
		return {
			{ id = 1, x = x, y = 0, z = z, alive = true },
			{ id = 2, x = x + 3, y = 0, z = z, alive = true },
		}
	end
	local function drain(sim: any, k: string): { any }
		local out = {}
		for _, ev in BossSim.drain(sim) do
			if ev.k == k then
				table.insert(out, ev)
			end
		end
		return out
	end

	---------------------------------------------------------------------------
	-- World bosses (BossSim: the world bosses and the War-Frame)
	---------------------------------------------------------------------------

	test(
		"Polish pass 4 #1 #2 #3: a phase line drops the wind-up and the cannons, then the boss stands its beat",
		function()
			local PB = Config.Boss.phaseBreak
			check(
				PB ~= nil and PB.time >= 1.5 and PB.time <= 3,
				"Config.Boss.phaseBreak: a stagger-long beat"
			)
			local sim = fight("RustjawPrime")
			local heroes = crowd(30, 0)
			local t = 10
			while #sim.pending == 0 and t < 30 do
				t += 0.1
				BossSim.step(sim, t, heroes)
			end
			check(#sim.pending > 0, "the boss winds up an attack")
			BossSim.drain(sim)
			-- hit it under the first phase line
			BossSim.damage(sim, "body", sim.maxHp * (1 - Config.Boss.phases[1]) + 1)
			local phases = drain(sim, "phase")
			check(#phases == 1 and phases[1].t == PB.time, "the phase event says how long the beat is")
			check(
				#sim.pending == 0,
				"its pending attacks are gone (the devices clear their telegraphs at a phase)"
			)
			check(sim.nextAttack >= t + PB.time - 1e-6, "no new attack inside the beat")
			for _, ob in sim.objectives do
				check(ob.nextFire >= t + PB.time - 1e-6, "the cannons wait out the beat")
			end
			-- through the beat: no step, no turn, no warn
			local x, z, yaw = sim.x, sim.z, sim.yaw
			local far = crowd(200, 120)
			local warned = 0
			local t2 = t
			while t2 < t + PB.time - 0.15 do
				t2 += 0.1
				BossSim.step(sim, t2, far)
				warned += #drain(sim, "warn")
			end
			check(warned == 0, "it warns nothing while it staggers")
			check(sim.x == x and sim.z == z and sim.yaw == yaw, "it stands its stagger and roar out")
			-- after it, it fights on
			while t2 < t + PB.time + 8 do
				t2 += 0.1
				BossSim.step(sim, t2, far)
				warned += #drain(sim, "warn")
			end
			check(warned > 0 and (sim.x ~= x or sim.z ~= z), "then it walks and attacks again")
		end
	)

	test("Polish pass 4 #4: a boss winding up a cone or lanes faces where its telegraph points", function()
		check(
			has(WFX, "lsh.aimYaw, lsh.aimUntil = ev.yaw, os.clock() + t")
				and has(
					WFX,
					"local wantYaw = if sh.aimYaw and os.clock() < (sh.aimUntil or 0) then sh.aimYaw else sh.tyaw"
				),
			"the drawn body holds the warned aim until the strike"
		)
	end)

	test(
		"Polish pass 4 #5: a homing shot's warning says how far it follows, and the reticle uses it",
		function()
			local found = false
			for _, b in Config.Boss.bosses do
				for _, a in b.attacks or {} do
					found = found or (a.shape == "homing" and (a.track or 0) > 0)
				end
			end
			check(found, "some boss has a homing attack")
			check(
				has(
					"src/shared/BossSim.luau",
					'track = if (p.shape == "homing" or p.shape == "grab") and p.track > 0' -- (2026-12-25: a grab too)
				),
				"the warn carries the track"
			)
			check(
				has(TELE, "c = BossTelegraph.homed(at, rt.Position, track, maxTrack)")
					and has(
						TELE,
						"reticle(Vector3.new(p[1], p[2], p[3]), ev.r or 10, groundY, t, ev.track, ev.maxTrack)"
					),
				"the reticle follows only as far as the shot will"
			)
		end
	)

	test("Polish pass 4 #22: a boss beaten in the air comes down to its ground as it collapses", function()
		check(
			has(WFX, "row.ground = s.y") and has(WFX, "d.vy = (d.vy or 0) + 140 * dt"),
			"the dying boss drops to its feet's ground"
		)
	end)

	---------------------------------------------------------------------------
	-- Mission bosses
	---------------------------------------------------------------------------

	test("Polish pass 4 #21: a story boss holds at its lane's start through the lane's warning", function()
		local sim = EnemySim.new(Config)
		local e = EnemySim.spawn(sim, "Skylance", 20, EnemySim.halfHeight(Config.Enemies.Skylance), 0, 5)
		assert(e, "spawned")
		e.noDash = true
		local h = { id = 1, x = 0, y = 3, z = 0, alive = true, lx = 0, lz = 1 }
		local t = 0
		for _ = 1, 30 do
			t += 1 / 30
			EnemySim.step(sim, t, { h })
			EnemySim.drainEvents(sim)
		end
		e.braceUntil = t + 1
		local x, z = e.x, e.z
		h.x, h.z = 40, 30 -- the hero moves off: it would chase or orbit
		for _ = 1, 20 do
			t += 1 / 30
			EnemySim.step(sim, t, { h })
			EnemySim.drainEvents(sim)
		end
		check(math.abs(e.x - x) < 0.01 and math.abs(e.z - z) < 0.01, "braced: it stands at the lane's start")
		check(
			has("src/server/Services/MissionService.luau", "EnemyService.brace(id, a.warn)"),
			"MissionService braces it on a lane's warn"
		)
	end)

	test(
		"Polish pass 4 #15: a masked fake shows hairline cracks as it is hurt, before its face cracks",
		function()
			local F = Config.Enemies.fakes
			check(F.hairlines == 3, "three hairlines (the CrackLine1..3 parts)")
			check(FakeRules.hairlines(Config, 1, false) == 0, "whole: none")
			check(FakeRules.hairlines(Config, 0.86, false) == 1, "a little hurt: one")
			check(FakeRules.hairlines(Config, 0.74, false) == 2, "more: two")
			check(FakeRules.hairlines(Config, 0.6, false) == 3, "near the crack: all three")
			check(FakeRules.hairlines(Config, 0.3, true) == 0, "unmasked: the full crack instead")
			local last = 0
			for k = 100, 51, -1 do
				local n = FakeRules.hairlines(Config, k / 100, false)
				check(n >= last, "never fewer as it is hurt")
				last = n
			end
			check(
				has(ER, "FakeRules.hairlines(Config, body.health")
					and has(ER, 'local line = tonumber(string.match(name, "^CrackLine(%d)$"))'),
				"the renderer draws them"
			)
		end
	)

	test("Polish pass 4 #16: a mini boss falls where it stands, a beat, then bursts", function()
		local TP = Config.Fx.robots.topple
		check(TP ~= nil and TP.kneel > 0 and TP.fall > 0 and TP.hold > 0, "Config.Fx.robots.topple")
		check(TP.kneel + TP.fall + TP.hold <= 2, "short enough not to stall the fight")
		check(has(ER, "function EnemyRenderer.topple(id: number, dir: Vector3"), "EnemyRenderer.topple")
		check(
			has(CC, "and dcfg.miniBoss") and has(CC, "and EnemyRenderer.topple("),
			"CombatClient topples mini bosses before any throw"
		)
		local n = 0
		for _, kind in Config.Enemies.order do
			local c = Config.Enemies[kind]
			if c.miniBoss and c.ai ~= "flyer" then
				n += 1
			end
		end
		check(n >= 3, "Bulwark, Skylance and the other ground mini bosses topple")
	end)

	---------------------------------------------------------------------------
	-- Robots on the device
	---------------------------------------------------------------------------

	test("Polish pass 4 #9: a flung robot bursts on the wall or ground it meets", function()
		check(
			has(ER, "local hit = Workspace:Raycast(prev, step + lead, flingRay)")
				and has(ER, "if stop or t >= FL.life"),
			"the arc is raycast each frame and stops on a hit"
		)
	end)

	test(
		"Polish pass 4 #10 #11: a robot gone from the packets waits for its defeat; a defeated one never comes back",
		function()
			check(has(ER, "local LINGER = 0.35") and has(ER, "body.goneAt = now"), "the body lingers")
			check(has(ER, "and not deadAt[id] then"), "dead ids are skipped in the packets")
			check(
				has(
					ER,
					"deadAt[id] = os.clock() -- (polish pass 4) a late packet from before the defeat never brings it back"
				),
				"a kill marks the id"
			)
			-- the two remotes really are different kinds (ordering between them is not kept)
			local R = require("../src/shared/Remotes") :: any
			local d, c = R.EnemyDelta, R.CombatEvents
			check(
				d and d.unreliable == true and c and not c.unreliable,
				"EnemyDelta unreliable, CombatEvents reliable"
			)
		end
	)

	test("Polish pass 4 #12: a pooled body comes back with no state from its last robot", function()
		for _, needle in
			{
				"body.goneAt = nil\n\tbody.actClip = nil",
				"body.stripUntil = nil",
				"body.tellUntil = nil",
				"body.freezeUntil = 0",
				"body.hairlines = nil",
			}
		do
			check(has(ER, needle), "release resets " .. needle)
		end
	end)

	test("Polish pass 4 #13 #14: a robot in a landing pose never runs its walk", function()
		check(has(ER, "if body.reactKind then\n\t\treturn false"), "no Roblox walk under a landing pose")
		check(has(ER, "local swingA = if flyer or lifted or react then 0 else swingMax"), "code legs still")
	end)

	test(
		"Polish pass 4 #17: the health byte never shows a hurt robot full or a standing one empty",
		function()
			check(EnemyBuffer.healthByte(100, 100) == 255, "whole: full")
			check(EnemyBuffer.healthByte(0, 100) == 0, "down: empty")
			check(EnemyBuffer.healthByte(4199, 4200) < 255, "a scratch shows")
			check(
				EnemyBuffer.healthByte(4199, 4200) / 255 < 0.999,
				"and the bar comes up (it shows under 0.999)"
			)
			check(EnemyBuffer.healthByte(1, 4200) >= 1, "a last sliver is not empty")
			check(math.abs(EnemyBuffer.healthByte(50, 100) / 255 - 0.5) < 0.01, "the middle stays the middle")
		end
	)

	test("Polish pass 4 #18 #19: robot bars keep a few pixels at any range (phones)", function()
		check(has(ER, "bar.Size = UDim2.new(math.max(3, UT.X * 1.6), 26, 0.35, 4)"), "the health bar")
		check(has(ER, "rally.Size = UDim2.new(math.max(1, HD.X * 0.9), 14"), "the Captain's rally")
	end)

	---------------------------------------------------------------------------
	-- The third pass's leftovers
	---------------------------------------------------------------------------

	test("Polish pass 4 #6: Unstoppable on the device runs the server's whole path", function()
		local eff = AbilityRules.effective(Config, "Unstoppable", 1, 1)
		check(eff.through == true, "Unstoppable goes through")
		local wall = {
			los = function()
				return true
			end,
			rayDist = function(_, _, _, _, _, _, _)
				return 12 -- a wall 12 studs ahead
			end,
			groundY = function()
				return 0
			end,
		}
		local plan = CastPlan.build(eff, 0, 3, 0, 0, 0, -1, nil, {}, wall, {})
		check(
			plan ~= nil and math.abs(((plan :: any).ez :: number) + eff.range) < 0.01,
			"the server plans its full range through the wall"
		)
		check(
			has(
				CC,
				"local d = if eff.through then eff.range else math.max(0, rayDist(origin, dir, eff.range) - 3)"
			),
			"the device dashes as far (each wall a ram)"
		)
		check(
			has("src/client/Controllers/MoveController.luau", "local RAM_MODES = { fly = true, dash = true"),
			"a dash rams walls on the device"
		)
	end)

	test("Polish pass 4 #7 #8: another hero's follow looks end when they are Downed", function()
		check(has(CC, "data.follow = casterFollow(r.a, r.c or r.o)"), "follow fields use the stop check")
		check(has(CC, 'if p:GetAttribute("Downed") == true then'), "Downed stops it")
		check(has(CFX, "local cut = follow and CombatFx.followCut[follow]"), "fields end on it")
		check(has(CFX, "local cut = CombatFx.followCut[at]"), "summons round the hero end on it")
	end)

	---------------------------------------------------------------------------
	-- Robot variety
	---------------------------------------------------------------------------

	test(
		"Polish pass 4 #20: every plot's robots can spawn in the open world; the Warden from level 10",
		function()
			local text = src("src/config/Incidents.luau")
				.. src("src/config/Events.luau")
				.. src("src/config/Contracts.luau")
			local swaps = {}
			for _, sw in Config.Enemies.variety.swaps do
				swaps[sw.kind] = sw.level
			end
			for _, plot in Config.Plots.plots do
				for _, kind in plot.robots or {} do
					local open = swaps[kind] ~= nil or string.find(text, '"' .. kind .. '"', 1, true) ~= nil
					check(open, plot.id .. "'s " .. kind .. " spawns in incidents, events or contracts")
				end
			end
			local rng = Rng.new(4)
			local function seen(level: number): boolean
				for _ = 1, 400 do
					for _, row in
						EnemyVariety.squad(Config, { { kind = "BruteBot", n = 4 } }, level, function()
							return rng:next()
						end)
					do
						if row.kind == "NullSentinel" then
							return true
						end
					end
				end
				return false
			end
			check(not seen(9), "no Warden below level 10")
			check(seen(10), "a Warden in some big squads from level 10")
		end
	)

	test("Polish pass 4 #0: every level band's squads bring the kinds its config unlocks", function()
		-- the headless sweep: incident-sized squads of the first robots at each level, many rolls; every type the
		-- level unlocks (EnemyVariety.unlocked) and that swaps in from those robots must show up
		local rng = Rng.new(9)
		local base = {
			{ kind = "BurglarBot", n = 2 },
			{ kind = "SparkDrone", n = 2 },
			{ kind = "BruteBot", n = 1 },
			{ kind = "SneakBot", n = 1 },
		}
		for _, level in { 1, 3, 5, 8, 10, 15, 25 } do
			local got = {}
			for _ = 1, 600 do
				for _, row in
					EnemyVariety.squad(Config, base, level, function()
						return rng:next()
					end)
				do
					got[row.kind] = true
				end
			end
			for _, kind in EnemyVariety.unlocked(Config, level) do
				check(got[kind] == true, string.format("level %d brings %s", level, kind))
			end
			local kinds = 0
			for _ in got do
				kinds += 1
			end
			check(kinds >= 4, string.format("level %d is never one kind", level))
		end
		check(BossMath ~= nil, "BossMath loads")
	end)
end
