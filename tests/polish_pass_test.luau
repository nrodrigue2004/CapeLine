-- The polish pass (2026-11-23; nate's playtest: "there is just soemthing wrong with this game", "it just lacks so
-- much polish"): one test per rough edge fixed in combat, movement, powers, robots, bosses, missions and PvP zones.
-- The list is notes/Polish Pass.md. Called from tests/run.luau:
--   require("./polish_pass_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local EnemySim = require("../src/shared/EnemySim")
	local MissionRules = require("../src/shared/MissionRules")
	local MoveMath = require("../src/shared/MoveMath")
	local LockRules = require("../src/shared/LockRules")

	local function src(path: string): string
		return fs.readFile(path)
	end
	local function has(text: string, needle: string): boolean
		return string.find(text, needle, 1, true) ~= nil
	end
	local function hero(x: number?, z: number?): any
		return { id = 1, x = x or 0, y = 3, z = z or 0, alive = true, lx = 0, lz = 1 }
	end
	-- step a sim for `seconds` at 30 Hz from `t0`, calling each(t, events) every frame
	local function run(
		sim: any,
		heroes: { any },
		t0: number,
		seconds: number,
		each: ((number, { any }) -> ())?
	): number
		local t = t0
		while t < t0 + seconds do
			t += 1 / 30
			EnemySim.step(sim, t, heroes)
			local evs = EnemySim.drainEvents(sim)
			if each then
				each(t, evs)
			end
		end
		return t
	end

	---------------------------------------------------------------------------
	-- Robots
	---------------------------------------------------------------------------

	test("Polish pass 1: a real hit makes a plain robot flinch (no new attack, its strike is cut)", function()
		local FL = Config.Enemies.flinch
		check(
			FL ~= nil and FL.time > 0 and FL.time < FL.every,
			"Config.Enemies.flinch: a short reel, not a lock"
		)
		local sim = EnemySim.new(Config)
		local e = EnemySim.spawn(sim, "SneakBot", 2, EnemySim.halfHeight(Config.Enemies.SneakBot), 0, 1)
		assert(e, "spawned")
		local h = hero()
		-- let it wind a strike up
		local told = false
		local t = run(sim, { h }, 0, 4, function(_, evs)
			for _, ev in evs do
				if ev.k == "tell" then
					told = true
				end
			end
		end)
		check(told, "it winds up a strike on a hero beside it")
		-- a hit mid wind-up: it flinches and the strike is cut
		table.insert(sim.tells, { e = e, hero = 1, coeff = 1, at = t + 0.1, reach = 6 })
		EnemySim.damage(sim, e.id, e.maxHealth * 0.1, 1, 0, 0)
		check(EnemySim.flinching(e, t), "flinching right after the hit")
		local landed = 0
		run(sim, { h }, t, FL.time * 0.9, function(_, evs)
			for _, ev in evs do
				if ev.k == "hit" or ev.k == "tell" then
					landed += 1
				end
			end
		end)
		check(landed == 0, "no strike lands and no new one starts while it reels")
		-- a damage-over-time tick never flinches; nor does a boss or a famous fake
		local sim2 = EnemySim.new(Config)
		local e2 = EnemySim.spawn(sim2, "BruteBot", 0, 3, 0, 1)
		assert(e2, "spawned")
		EnemySim.damage(sim2, e2.id, e2.maxHealth * 0.01, 1, 0, 0)
		check(not EnemySim.flinching(e2, sim2.now), "a tiny tick never flinches")
		check(
			not EnemySim.flinches(
				Config,
				{ cfg = Config.Enemies.Radiant, maxHealth = 100, ai = "flyer" },
				50,
				0
			),
			"a famous fake never flinches (its script owns its timing)"
		)
		check(
			not EnemySim.flinches(
				Config,
				{ cfg = Config.Enemies.Turret, maxHealth = 100, ai = "sentry" },
				50,
				0
			),
			"a planted sentry never flinches"
		)
		check(
			not EnemySim.flinches(
				Config,
				{ cfg = Config.Enemies.BruteBot, maxHealth = 100, ai = "brute", boss = true },
				50,
				0
			),
			"a mission's boss robot never flinches"
		)
		check(
			not EnemySim.flinches(
				Config,
				{ cfg = Config.Enemies.BruteBot, maxHealth = 100, ai = "brute" },
				50,
				1
			),
			"a blocked hit never flinches"
		)
	end)

	test("Polish pass 2: a robot under a non-stop combo still fights back between flinches", function()
		local FL = Config.Enemies.flinch
		local sim = EnemySim.new(Config)
		local e = EnemySim.spawn(sim, "BurglarBot", 12, EnemySim.halfHeight(Config.Enemies.BurglarBot), 0, 1)
		assert(e, "spawned")
		e.maxHealth, e.health = 1e9, 1e9
		local h = hero()
		local flinched, shots = 0, 0
		local nextHit = 0
		run(sim, { h }, 0, 20, function(t, evs)
			if t >= nextHit then
				nextHit = t + 0.3 -- a hit every 0.3 s
				local was = EnemySim.flinching(e, t)
				EnemySim.damage(sim, e.id, e.maxHealth * 0.05, 1, 0, 0)
				e.health = e.maxHealth -- (it never falls: only its flinches count)
				if not was and EnemySim.flinching(e, t) then
					flinched += 1
				end
			end
			for _, ev in evs do
				if ev.k == "shot" then
					shots += 1
				end
			end
		end)
		check(
			flinched >= 10 and flinched <= math.ceil(20 / FL.every) + 1,
			"flinches at most once each flinch.every s"
		)
		check(shots > 0, "it still gets shots off between flinches (never a stun-lock)")
	end)

	test("Polish pass 3: biters stand at the hero's edge, never inside the hero", function()
		for _, kind in { "Swarmer", "WindupToy", "SaltDog" } do
			local cfg = Config.Enemies[kind]
			local sim = EnemySim.new(Config)
			local e = EnemySim.spawn(sim, kind, 30, EnemySim.halfHeight(cfg), 0, 5)
			assert(e, kind)
			local h = hero()
			local inside, bites = 0, 0
			run(sim, { h }, 0, 30, function(t, evs)
				h.x, h.z = math.cos(t * 0.3) * 10, math.sin(t * 0.3) * 10
				local d = math.sqrt((e.x - h.x) ^ 2 + (e.z - h.z) ^ 2)
				if t > 3 and d < 1.6 then
					inside += 1 / 30
				end
				for _, ev in evs do
					if ev.k == "hit" then
						bites += 1
					end
				end
			end)
			-- (before the fix a Swarmer stood inside a circling hero 26 s of 27; now only a moment as the hero walks
			-- into it, before its 10 Hz brain steps it back out)
			check(inside < 1.5, kind .. " spends under 1.5 s of 27 inside the hero (" .. inside .. " s)")
			check(bites > 5, kind .. " still bites from its ring")
			check(EnemySim.standOff(e) < cfg.attackRange, kind .. ": the ring is inside its bite reach")
		end
	end)

	test("Polish pass 4: a robot pushed off a kerb by its pack keeps its feet on the floor", function()
		local sim = EnemySim.new(Config, {
			heightAt = function(x: number)
				return if x > 1 then 2 else 0
			end,
		})
		local cfg = Config.Enemies.BruteBot
		local a = EnemySim.spawn(sim, "BruteBot", 0.6, EnemySim.halfHeight(cfg), 0, 1)
		local b = EnemySim.spawn(sim, "BruteBot", -0.6, EnemySim.halfHeight(cfg), 0, 1)
		assert(a and b, "spawned")
		run(sim, {}, 0, 1)
		for _, e in { a, b } do
			local floor = sim.heightAt(e.x, e.z, e.y)
			check(math.abs(e.y - EnemySim.halfHeight(cfg) - floor) < 0.05, "feet on its floor at x " .. e.x)
		end
		check(
			has(src("src/shared/EnemySim.luau"), "feet stay on the floor it was pushed onto"),
			"separate re-grounds"
		)
	end)

	---------------------------------------------------------------------------
	-- Missions
	---------------------------------------------------------------------------

	test("Polish pass 5: a mission squad never comes down in a member's lap", function()
		local clear = Config.Story.spawnClear
		check(type(clear) == "number" and clear >= 8, "Config.Story.spawnClear")
		-- a roof the size of a ring's last try: every spot but the inner ones is off the floor
		local function roof(x: number, z: number): number
			return if math.sqrt(x * x + z * z) <= 5 then 40 else 0
		end
		local heroes = { { 0, 0 } }
		local worst = math.huge
		for i = 1, 12 do
			local a = i / 12 * math.pi * 2
			local x, z = MissionRules.ringSpot(roof, 0, 0, a, 20, nil, heroes, clear)
			worst = math.min(worst, math.sqrt(x * x + z * z))
		end
		-- the roof is too small to keep clear: it takes the floor spot farthest from the hero, never 1.5 studs
		check(worst >= 3.9, "the farthest spot on the roof (" .. worst .. " studs), not the point itself")
		-- open ground with the hero standing on the ring: spots near them move off
		local flat = function()
			return 0
		end
		local onRing = { { 20, 0 } }
		local x, z = MissionRules.ringSpot(flat, 0, 0, 0, 20, nil, onRing, clear)
		check(math.sqrt((x - 20) ^ 2 + z ^ 2) >= clear, "a spot on a member moves in, clear of them")
		-- without heroes nothing changes
		local x2, z2 = MissionRules.ringSpot(flat, 0, 0, 0, 20)
		check(math.abs(x2 - 20) < 1e-6 and math.abs(z2) < 1e-6, "the old ring without heroes")
		check(
			has(
				src("src/server/Services/MissionService.luau"),
				"MissionRules.ringSpot(floorAt, at.X, at.Z, a, r, nil, avoid"
			),
			"MissionService's squads pass the members"
		)
	end)

	test("Polish pass 6: a failsafe robot comes back beside its hero, never on them", function()
		local dx, dz = MissionRules.besideSpot(0.2, 0.1, 7)
		check(math.abs(dx * dx + dz * dz - 1) < 1e-6, "a unit way even straight over the hero")
		local ax, az = MissionRules.besideSpot(30, 40, 1)
		check(math.abs(ax - 0.6) < 1e-6 and math.abs(az - 0.8) < 1e-6, "the way it was off the hero")
		local bx = MissionRules.besideSpot(0, 0, 2)
		local cx = MissionRules.besideSpot(0, 0, 3)
		check(bx ~= cx, "robots of one step spread round")
		check(
			has(src("src/server/Services/MissionService.luau"), "MissionRules.besideSpot(e.x - best.X"),
			"MissionService's failsafe uses it at spawnClear studs"
		)
	end)

	---------------------------------------------------------------------------
	-- Bosses
	---------------------------------------------------------------------------

	test("Polish pass 7: every mission boss telegraph gives a new hero 1 s or more", function()
		for name, K in Config.Story.bossScripts do
			for id, a in K.attacks do
				check((a.warn or 0) >= 1, name .. "." .. id .. " warn")
				if a.warnFast then
					check(a.warnFast >= 1, name .. "." .. id .. " warnFast " .. a.warnFast)
				end
			end
		end
	end)

	test("Polish pass 8: a boss's phase break or fall clears its own telegraphs on the floor", function()
		local tele = src("src/client/Fx/BossTelegraph.luau")
		local wfx = src("src/client/Fx/WorldFx.luau")
		check(has(tele, "function BossTelegraph.clear(key: any): number"), "BossTelegraph.clear")
		check(has(tele, "drawingKey = BossTelegraph.keyOf(ev)"), "every warn is tagged with its boss")
		check(
			has(wfx, 'if ev.k == "phase" or ev.k == "dead" then')
				and has(wfx, "BossTelegraph.clear(BossTelegraph.keyOf(ev))"),
			"WorldFx clears on a phase or a fall"
		)
		-- the servers do wipe the pending attack at a phase (so the floor must follow)
		check(has(src("src/shared/BossSim.luau"), "sim.pending = {}"), "BossSim wipes its pending attacks")
		check(
			has(src("src/shared/FakeBoss.luau"), "st.pending = nil -- a phase break"),
			"FakeBoss wipes its own"
		)
	end)

	---------------------------------------------------------------------------
	-- Movement
	---------------------------------------------------------------------------

	test("Polish pass 9: stamina refills in every mode with no drain of its own", function()
		local mc = src("src/client/Controllers/MoveController.luau")
		-- every mode of the controller's step chain either steps stamina, drains it, or rests
		local own =
			{ ground = true, air = true, glide = true, fly = true, crawl = true, wall = true, wallrun = true }
		-- the feel moves' own short modes (a slide, roll, vault or pole swing under a second) step before the chain
		for _, m in { "powerSlide", "feelRoll", "feelVault", "poleSwing" } do
			own[m] = true
		end
		for mode in string.gmatch(mc, '\n\telseif mode == "(%a+)" then') do
			check(own[mode] or MoveMath.restsStamina(mode), mode .. " has a stamina rule")
		end
		check(has(mc, "if MoveMath.restsStamina(mode) then"), "the controller rests them")
		local M = Config.Move
		local s = MoveMath.staminaStep(M, 0, false, false, 1, 5)
		check(s > 0, "resting refills like the air")
	end)

	---------------------------------------------------------------------------
	-- Lock-on
	---------------------------------------------------------------------------

	test("Polish pass 10: the soft lock keeps its robot when another is barely better", function()
		local S = Config.Combat.lock.soft
		check((S.stick or 0) > 0, "Config.Combat.lock.soft.stick")
		local cam = { x = 0, y = 5, z = 0, lx = 0, ly = 0, lz = -1 }
		local h = { x = 0, y = 3, z = 0 }
		local flips, held = 0, nil
		for i = 1, 60 do
			local wob = if i % 2 == 0 then 0.4 else -0.4
			local cands = {
				{ id = 1, x = -2 + wob, y = 3, z = -30, size = 6 },
				{ id = 2, x = 2 + wob, y = 3, z = -30, size = 6 },
			}
			local k = LockRules.pick(cands, cam, h, S.range, S.angle, held, S.stick)
			local id = k and cands[k].id
			if held and id ~= held then
				flips += 1
			end
			held = id
		end
		check(flips == 0, "no flip-flop between two robots side by side (" .. flips .. ")")
		-- a clearly better one still takes it
		local cands = {
			{ id = 1, x = 14, y = 3, z = -30, size = 6 },
			{ id = 2, x = 0, y = 3, z = -30, size = 6 },
		}
		local k = LockRules.pick(cands, cam, h, S.range, S.angle, 1, S.stick)
		check(k == 2, "a robot dead ahead takes the lock from one at the edge")
		check(
			has(src("src/client/Controllers/LockClient.luau"), "S.stick"),
			"LockClient passes the held target"
		)
	end)

	---------------------------------------------------------------------------
	-- Powers
	---------------------------------------------------------------------------

	test("Polish pass 12: a held charge drops when the hero is stunned, lifted or Downed", function()
		local cc = src("src/client/Controllers/CombatClient.luau")
		check(
			has(cc, 'local HOLD_BREAKS = { "stun", "knockup", "float" }'),
			"the breaks match CombatClient.fire's"
		)
		check(
			has(cc, "local stopped = not hum0 or hum0.Health <= 0 or PvpClient.downed()"),
			"Downed or defeated drops it"
		)
		check(has(cc, "HeroAnimator.stopAction(player)"), "the charge pose stops")
	end)

	test("Polish pass 13: robots past the attacker cap circle the fight instead of wandering off", function()
		local caps = Config.Enemies.caps
		check((caps.waitRing or 0) > 0, "Config.Enemies.caps.waitRing")
		local sim = EnemySim.new(Config)
		local list = {}
		for i = 1, caps.attackingOneHero + 3 do
			local a = i / (caps.attackingOneHero + 3) * math.pi * 2
			local e = EnemySim.spawn(sim, "BurglarBot", math.cos(a) * 25, 3, math.sin(a) * 25, 3)
			assert(e, "spawned")
			e.dmgMult = 0
			table.insert(list, e)
		end
		local h = hero()
		run(sim, { h }, 0, 12)
		local waiting, far = 0, 0
		for _, e in list do
			local d = math.sqrt(e.x * e.x + e.z * e.z)
			if not e.target then
				waiting += 1
				check(e.state == EnemySim.CHASE, "a waiting robot is in the fight, not patrolling")
			end
			if d > caps.waitRing + 12 then
				far += 1
			end
		end
		check(waiting >= 1, "some wait their turn (" .. waiting .. ")")
		check(far == 0, "none wanders away from the fight")
		-- one falls: a waiting one steps in
		local fighter
		for _, e in list do
			if e.target then
				fighter = e
				break
			end
		end
		assert(fighter, "a fighter")
		EnemySim.damage(sim, fighter.id, math.huge, 1)
		run(sim, { h }, sim.now, 1)
		local fighting = 0
		for _, e in list do
			if e.alive and e.target then
				fighting += 1
			end
		end
		check(fighting >= caps.attackingOneHero - 1, "a waiting robot takes the free place")
	end)

	test("Polish pass 14: a revived hero gets a moment before robots and bosses can hit again", function()
		check((Config.Pvp.downed.reviveGrace or 0) >= 1.5, "Config.Pvp.downed.reviveGrace")
		local hs = src("src/server/Services/HeroService.luau")
		check(has(hs, "if HeroService.reviveSafe(hero, now, source) then"), "HeroService.damage asks first")
		check(has(hs, "and not source.pvp"), "PvP hits are not covered")
		check(
			has(
				src("src/server/Services/DeathService.luau"),
				"hero.reviveSafeUntil = os.clock() + (D.reviveGrace or 0)"
			),
			"DeathService's revive opens it"
		)
	end)

	test("Polish pass 15: every defeat and hold step has a marker that leads somewhere", function()
		check(MissionRules.markRobot(1, true, Config.Story.markLast), "the last robot is marked")
		check(not MissionRules.markRobot(8, true, Config.Story.markLast), "a full squad: the step's point")
		check(MissionRules.markRobot(8, false, Config.Story.markLast), "no point: the nearest robot")
		check(not MissionRules.markRobot(0, false, Config.Story.markLast), "none left: no marker")
		local ms = src("src/server/Services/MissionService.luau")
		check(has(ms, 'elseif k == "hold" and track.points then'), "a hold step's next ring")
		check(has(ms, "MissionRules.markRobot(alive, point ~= nil, S.markLast)"), "defeat steps use it")
	end)

	test("Polish pass 16: burning patches never stack on a hero standing in several", function()
		local sim = EnemySim.new(Config)
		local Z = Config.Enemies.Bomber.zone
		for k = 1, 3 do
			table.insert(sim.zones, {
				x = k * 0.5,
				y = 3,
				z = 0,
				r = Z.radius,
				untilT = 4,
				nextTick = Z.tick,
				tick = Z.tick,
				damage = 5,
				enemyId = 1,
			})
		end
		local h = hero()
		local hits = 0
		run(sim, { h }, 0, 3.9, function(_, evs)
			for _, ev in evs do
				if ev.k == "hit" then
					hits += 1
				end
			end
		end)
		local most = math.floor(3.9 / Z.tick) + 1
		check(
			hits > 0 and hits <= most,
			"one burn a tick from three patches (" .. hits .. ", most " .. most .. ")"
		)
	end)

	test("Polish pass 17: a mission boss's floor slam never hits a hero flying high over it", function()
		local lim = Config.Story.bossHitHeight
		check(type(lim) == "number" and lim >= 12, "Config.Story.bossHitHeight over a leap's height")
		check(MissionRules.strikeReaches(10, 10 + 8, lim), "a hero on the floor or leaping is hit")
		check(not MissionRules.strikeReaches(10, 10 + 40, lim), "a hero flying 40 up is not")
		check(
			has(
				src("src/server/Services/MissionService.luau"),
				"MissionRules.strikeReaches(floorY, p.Y, S.bossHitHeight)"
			),
			"MissionService checks it on every strike"
		)
	end)

	test("Polish pass 18: fast travel's arrival eases into the follow camera", function()
		check(
			has(
				src("src/client/Controllers/TravelClient.luau"),
				"CameraController.blendFrom(last, Config.Cinema.camera.blendOut)"
			),
			"TravelClient blends out"
		)
	end)

	test("Polish pass 19: Downed or defeated, the lock lets go of the camera", function()
		check(
			has(
				src("src/client/Controllers/LockClient.luau"),
				"if not root or not hum or hum.Health <= 0 or PvpClient.downed() then"
			),
			"LockClient lets go"
		)
	end)

	test("Polish pass 20: a parried or dodged robot hit carries no throw, net or hook pull", function()
		local es = src("src/server/Services/EnemyService.luau")
		check(has(es, "function EnemyService.hitLands(taken: number): boolean"), "EnemyService.hitLands")
		check(
			has(es, "if hero.alive and not hero.downed and EnemyService.hitLands(taken) then"),
			"the throw, cc and pull wait on it"
		)
	end)

	test("Polish pass 11: a hit breaks a Sniper's aim, so its round never comes", function()
		local cfg = Config.Enemies.Sniper
		local sim = EnemySim.new(Config)
		local e = EnemySim.spawn(sim, "Sniper", 30, EnemySim.halfHeight(cfg), 0, 3)
		assert(e, "spawned")
		local h = hero()
		local aimed = false
		local t = run(sim, { h }, 0, 15, function(_, evs)
			for _, ev in evs do
				if ev.k == "aim" then
					aimed = true
				end
			end
		end)
		check(aimed, "it aims at the hero")
		-- aim again, then hit it mid-aim
		e.aimUntil, e.aimHero = t + 1, 1
		e.lockX, e.lockY, e.lockZ = 0, 4.5, 0
		EnemySim.damage(sim, e.id, e.maxHealth * 0.1, 1, 0, 0)
		check(e.aimUntil == 0, "the aim breaks")
		local rounds = 0
		run(sim, { h }, t, 1.2, function(_, evs)
			for _, ev in evs do
				if ev.k == "shot" and ev.e == e.id then
					rounds += 1
				end
			end
		end)
		check(rounds == 0, "no round from the broken aim")
	end)
end
