-- Hit feel (missions lane 2026-11-23, Everything Left 839; nate: "game just isnt satisfying to play besides flying
-- through buildings", and earlier the player "takes too much damage"; Config.Combat.feel, Shared.HitFeel). Checked:
--   * the reaction class of a hit by its strength (tick, light, heavy, launch, juggle, finisher); bosses never fly
--   * the caps: one hit-stop, the hit-stop bucket under a hail of hits, the kick, punch and shake, Reduce flashing
--   * the combo counter (window, tier words once, the ramp's cap) and the finisher rules (wave clear, pieces)
--   * the server's sim: juggles pop from where the robot is (and the cap spikes it), a hard landing bounces, slides and
--     knocks down (with its "react" events), a wall that holds splats it, a plain strike's tell lands only on a hero
--     still in reach (stepping out of it dodges)
--   * the damage-taken sim: a level-matched solo hero standing in a normal mission wave keeps at least half its health
--     (and the old numbers, 0.7 wave hits and no grace, kept less), the hurt grace and the dodge windows
--   * the wiring: the wire kinds, MoveEvade, the grace in HeroService, the HUD, the finisher kind
-- Called from tests/run.luau: require("./hit_feel_test")({ test = test, check = check, Config = Config })
-- ONLY="Hit feel" runs just these.

local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local HitFeel = require("../src/shared/HitFeel")
	local EnemySim = require("../src/shared/EnemySim")
	local Formulas = require("../src/shared/Formulas")
	local CinemaPlan = require("../src/shared/CinemaPlan")
	local Remotes = require("../src/shared/Remotes")
	local Status = require("../src/shared/Status")
	local F = Config.Combat.feel

	local function has(path: string, needle: string): boolean
		return string.find(fs.readFile(path), needle, 1, true) ~= nil
	end

	local function world(height: ((number, number) -> number)?)
		local seed = 11
		return EnemySim.new(Config, {
			heightAt = function(x: number, z: number)
				return if height then height(x, z) else 0
			end,
			random = function()
				seed = (seed * 1103515245 + 12345) % 2147483648
				return seed / 2147483648
			end,
		})
	end

	local function ground(kind: string, sim: any, x: number, z: number, level: number?): any
		local cfg = Config.Enemies[kind]
		return EnemySim.spawn(sim, kind, x, if cfg.flies then 6 else EnemySim.halfHeight(cfg), z, level or 10)
	end

	test(
		"Hit feel: the reaction class by strength, crits up one, bosses never thrown, juggles and finishers",
		function()
			check(HitFeel.react(F, { tick = true, crit = true }) == "tick", "a tick only flashes")
			check(HitFeel.react(F, { kind = "jab" }) == "light", "a basic jab flinches")
			check(HitFeel.react(F, { kind = "strike" }) == "heavy", "a skill staggers")
			check(HitFeel.react(F, { kind = "jab", heavy = true }) == "heavy", "a heavy coeff staggers")
			check(HitFeel.react(F, { kind = "heavy" }) == "launch", "a smash launches")
			check(HitFeel.react(F, { kind = "super" }) == "launch", "a super launches")
			check(HitFeel.react(F, { kind = "jab", crit = true }) == "heavy", "a crit jab staggers")
			check(HitFeel.react(F, { kind = "strike", crit = true }) == "launch", "a crit skill launches")
			check(HitFeel.react(F, { kind = "super", boss = true }) == "heavy", "a boss staggers at most")
			check(HitFeel.react(F, { kind = "jab", boss = true }) == "light", "a boss flinches at a jab")
			check(
				HitFeel.react(F, { kind = "heavy", immune = true }) == "heavy",
				"a planted sentry never flies"
			)
			check(HitFeel.react(F, { kind = "jab", airborne = true }) == "juggle", "a hit in the air juggles")
			check(
				HitFeel.react(F, { kind = "jab", killed = true, tick = true }) == "finisher",
				"the kill is the finisher"
			)
			check(
				HitFeel.bigger(F, "launch", "light") and not HitFeel.bigger(F, "light", "heavy"),
				"class order"
			)
			-- every class has its numbers, the bigger the class the bigger the stop (juggle is a quick pop)
			for _, cls in F.order do
				local r = F.classes[cls]
				check(r ~= nil and type(r.stop) == "number" and #r.shake == 2, cls .. " has its row")
			end
			local C = F.classes
			check(C.tick.stop == 0 and C.tick.kick == 0, "ticks never stop or kick")
			check(C.light.stop < C.heavy.stop and C.heavy.stop < C.launch.stop, "stops grow with strength")
			check(C.launch.stop < C.finisher.stop, "the finisher stops longest")
			check(
				C.light.stop == Config.Combat.hitPause and C.heavy.stop == Config.Combat.critPause,
				"weighty hits kept"
			)
			-- the launch kinds are the knock kinds that throw
			for k in F.launchKinds do
				check(Config.Combat.knock.kinds[k] ~= nil, k .. " is a knock kind")
			end
		end
	)

	test("Hit feel: caps on hit-stop, kick, punch and shake; Reduce flashing turns them off", function()
		local b = HitFeel.bucket(F, 0)
		local one = HitFeel.stop(F, "finisher", b, 0, false, 5)
		check(one <= F.caps.stop + 1e-9, "one stop is at most caps.stop")
		-- a hail: 30 launches in one second never freeze more than the bucket and its refill
		b = HitFeel.bucket(F, 0)
		local total = 0
		for i = 1, 30 do
			total += HitFeel.stop(F, "launch", b, i / 30, false)
		end
		check(total <= F.caps.bucket + F.caps.refill + 1e-6, string.format("a hail froze %.2f s", total))
		check(total > F.classes.launch.stop, "but more than one hit still stops")
		-- the bucket refills
		local later = HitFeel.stop(F, "heavy", b, 10, false)
		check(later == F.classes.heavy.stop, "a rested bucket gives the full stop")
		check(HitFeel.stop(F, "finisher", HitFeel.bucket(F, 0), 0, true) == 0, "Reduce flashing: no stop")
		for _, cls in F.order do
			check(HitFeel.kick(F, cls, 3, false) <= F.caps.kick, cls .. " kick capped")
			check(HitFeel.punch(F, cls, 3, false) <= F.caps.punch, cls .. " punch capped")
			local _, amt = HitFeel.shake(F, cls)
			check(amt <= F.caps.shake, cls .. " shake capped")
			check(
				HitFeel.kick(F, cls, 1, true) == 0 and HitFeel.punch(F, cls, 1, true) == 0,
				cls .. " off reduced"
			)
		end
		check(HitFeel.kick(F, "heavy", 0, false) == 0, "Camera motion Off: no kick")
	end)

	test("Hit feel: the combo counter, its tiers once, its ramp and the finisher rules", function()
		local c = HitFeel.newCombo()
		local words = {}
		local t = 0
		for _ = 1, 25 do
			t += 0.3
			local _, w = HitFeel.combo(F, c, t, 1)
			if w then
				table.insert(words, w)
			end
		end
		check(c.count == 25, "the chain counts every hit")
		check(#words == 3 and words[1] == "SOLID" and words[3] == "SAVAGE", "each tier's word once")
		check(
			not HitFeel.comboShown(F, F.combo.show - 1) and HitFeel.comboShown(F, F.combo.show),
			"shows from show"
		)
		check(HitFeel.ramp(F, 1) == 1, "the first hit is plain")
		check(HitFeel.ramp(F, 3) > HitFeel.ramp(F, 2), "the ramp climbs")
		check(math.abs(HitFeel.ramp(F, 1000) - (1 + F.combo.max)) < 1e-9, "the ramp is capped")
		HitFeel.combo(F, c, t + F.combo.window + 0.1, 2)
		check(c.count == 2 and c.tier == 0, "a gap drops the chain")
		check(c.best == 25, "the best chain is kept")
		-- the finisher: the last robot of a fight
		check(HitFeel.waveClear(F, 0, F.finisher.waveMin), "the last of a fight slows time")
		check(not HitFeel.waveClear(F, 1, 10), "not while another robot is near")
		check(not HitFeel.waveClear(F, 0, F.finisher.waveMin - 1), "not a lone robot")
		check(CinemaPlan.FINISHERS.waveClear == true, "waveClear is a finisher kind")
		check(HitFeel.parts(F, "low", 99) < HitFeel.parts(F, "high", 99), "fewer pieces on low")
		check(HitFeel.parts(F, "high", 1) == 1, "pieces stay inside the debris budget")
		-- wearing down: smoke below its share (never on low), a limp lower still
		local smoke, limp = HitFeel.wear(F, 0.2, false)
		check(smoke and limp > 0, "a badly hurt robot smokes and limps")
		check(not (HitFeel.wear(F, 0.2, true)), "no smoke on the low preset")
		local s1, l1 = HitFeel.wear(F, 0.9, false)
		check(not s1 and l1 == 0, "a fresh robot neither smokes nor limps")
	end)

	test("Hit feel: juggles pop from where the robot is; past the cap the hit spikes it down", function()
		local sim = world()
		local e = ground("BurglarBot", sim, 0, 0)
		local y0 = e.y
		check(EnemySim.launch(sim, e.id, 1, 0, 28, 8, 65, 1), "launched")
		local t = 0
		for _ = 1, 6 do
			t += 1 / 30
			EnemySim.step(sim, t, {})
		end
		local high = e.y
		check(high > y0 + 2, "in the air")
		check(EnemySim.juggle(sim, e.id, 1, 0, 1), "a hit in the air pops it")
		t += 1 / 30
		EnemySim.step(sim, t, {})
		check(e.y >= high - 0.5, string.format("no snap down (%.1f -> %.1f)", high, e.y))
		local pops = 1
		while EnemySim.juggle(sim, e.id, 1, 0, 1) do
			pops += 1
			check(pops <= F.juggle.max, "the pops are capped")
		end
		check(pops == F.juggle.max, "pops up to the cap")
		check(EnemySim.launching(sim, e.id), "still falling after the spike")
		for _ = 1, 150 do
			t += 1 / 30
			EnemySim.step(sim, t, {})
		end
		check(not EnemySim.launching(sim, e.id), "it comes down")
		check(math.abs(e.y - y0) < 0.6, "on its feet's floor")
	end)

	test("Hit feel: a hard landing bounces, skids and knocks down; a wall that holds splats", function()
		local sim = world()
		local e = ground("BurglarBot", sim, 0, 0)
		EnemySim.launch(sim, e.id, 1, 0, 28, 8, 65, 1) -- a heavy (Config.Combat.knock.kinds.heavy)
		local seen = {}
		local t = 0
		local stunned = false
		for _ = 1, 120 do
			t += 1 / 30
			EnemySim.step(sim, t, {})
			for _, ev in EnemySim.drainEvents(sim) do
				if ev.k == "react" and ev.e == e.id then
					table.insert(seen, ev.what)
					if ev.what == "down" then
						stunned = Status.has(e.status, "stun", t)
					end
				end
			end
		end
		check(
			#seen == 3 and seen[1] == "bounce" and seen[2] == "slide" and seen[3] == "down",
			table.concat(seen, ",")
		)
		check(stunned, "knocked down")
		-- a jab-strength shove never bounces
		check(HitFeel.land(F, 20, 0) == nil, "a soft landing lands on its feet")
		check(HitFeel.land(F, Config.Combat.knock.kinds.strike.speed, 0) == "slide", "a skill's throw skids")
		check(HitFeel.land(F, Config.Combat.knock.kinds.heavy.speed, 0) == "bounce", "a smash bounces")
		check(
			HitFeel.land(F, 200, 1) == "slide" and HitFeel.land(F, 200, 2) == "down",
			"one bounce, one slide"
		)
		-- a wall that holds (x > 10 is a 50-stud building; no ImpactService here: it never breaks)
		local sim2 = world(function(x: number)
			return if x > 10 then 50 else 0
		end)
		local w = ground("BurglarBot", sim2, 0, 0)
		EnemySim.launch(sim2, w.id, 1, 0, 40, 6, 60, 1)
		local splat = false
		t = 0
		for _ = 1, 60 do
			t += 1 / 30
			EnemySim.step(sim2, t, {})
			for _, ev in EnemySim.drainEvents(sim2) do
				if ev.k == "react" and ev.what == "splat" then
					splat = true
					check(ev.dx > 0.9, "splat carries the throw's way")
				end
			end
		end
		check(splat, "a wall that holds splats it")
		check(w.x < 10, "never through the wall")
	end)

	test("Hit feel: a plain strike's tell lands only on a hero still in reach", function()
		local function fight(stepOut: boolean): (boolean, boolean, number)
			local sim = world()
			local e = ground("Grappler", sim, 0, 0, 10)
			local hero = { id = 1, x = 0, y = 3, z = 3, alive = true, lx = 0, lz = -1 }
			local tellAt, hitAt = -1, -1
			local swung = false
			local t = 0
			for _ = 1, 90 do
				t += 1 / 30
				EnemySim.step(sim, t, { hero })
				for _, ev in EnemySim.drainEvents(sim) do
					if ev.k == "tell" and ev.e == e.id and tellAt < 0 then
						tellAt = t
						if stepOut then
							hero.z = 40 -- a dodge out of reach
						end
					elseif ev.k == "hit" and ev.hero == 1 and hitAt < 0 then
						hitAt = t
					elseif ev.k == "swing" and ev.e == e.id then
						swung = true
					end
				end
				if tellAt > 0 and t > tellAt + 0.6 then
					break
				end
			end
			return tellAt > 0, swung, if hitAt > 0 and tellAt > 0 then hitAt - tellAt else -1
		end
		local told, swung, delay = fight(false)
		check(told and swung, "the punch shows its tell, then swings")
		check(
			delay >= Config.Enemies.melee.tell - 1e-6,
			string.format("the blow lands after the tell (%.2f s)", delay)
		)
		local told2, swung2, delay2 = fight(true)
		check(told2 and swung2 and delay2 < 0, "stepping out of reach dodges it")
	end)

	-- A level-matched solo hero, no gear, no dodging or blocking, standing in a normal mission wave (Config.Story's
	-- wave squads at the run's foe level, each robot at the wave's hit share), beating the nearest robot at the
	-- 2026-11-20 model (1.8 x Power a second, 70% uptime) times the basics' powerDamage. Returns the share of health left
	-- when the wave is down (0 if the hero went down first). grace: the hurt grace (HeroService) on.
	local WAVES = {
		{ { "SparkDrone", 2 }, { "BurglarBot", 2 } },
		{ { "BurglarBot", 2 }, { "Sniper", 1 } },
		{ { "SparkDrone", 2 }, { "SneakBot", 2 }, { "BruteBot", 2 } },
		{ { "Interceptor", 2 }, { "Grappler", 1 }, { "SparkDrone", 2 }, { "Bomber", 1 } },
	}
	local function wave(list: { any }, level: number, dmg: number, grace: boolean): number
		local sim = world()
		local ids = {}
		local n = 0
		for _, w in list do
			for _ = 1, w[2] do
				n += 1
				local a = n / 6 * math.pi * 2
				local e = ground(w[1], sim, math.cos(a) * 18, 40 + math.sin(a) * 18, level)
				e.dmgMult = dmg
				table.insert(ids, e.id)
			end
		end
		local max = Formulas.health(Config, level)
		local hp = max
		local graceUntil = 0
		local hero = { id = 1, x = 0, y = 3, z = 0, alive = true, lx = 0, lz = 1 }
		-- (polish pass 23, updated on purpose) past the robots' curve start (Config.Enemies.scale.curve) robots grow
		-- with the typical hero's damage (Formulas.robotScale), so the model's hero grows with it too: level 15's
		-- gearless damage x the typical hero's growth from 15 (Formulas.heroCurve; ranks and gear every level 40
		-- has). Its health stays the gearless Formulas.health, the hard case.
		local curve = Config.Enemies.scale.curve
		local at = if curve and level > curve.from then curve.from else level
		local dps = 1.8 * Formulas.power(Config, at) * 0.7 * Config.Combat.powerDamage.basic
		if at ~= level then
			dps *= (Formulas.heroCurve(Config, level) :: number) / (Formulas.heroCurve(Config, at) :: number)
		end
		local t = 0
		while t < 120 do
			t += 1 / 30
			EnemySim.step(sim, t, { hero })
			for _, ev in EnemySim.drainEvents(sim) do
				if ev.k == "hit" and ev.hero == 1 then
					local d = ev.damage
					if grace then
						d, graceUntil = HitFeel.grace(F, graceUntil, t, d, max)
					end
					hp -= d
				end
			end
			if hp <= 0 then
				return 0
			end
			local best, bd = nil, math.huge
			for _, id in ids do
				local e = sim.byId[id]
				if e and e.alive then
					local d = (e.x - hero.x) ^ 2 + (e.z - hero.z) ^ 2
					if d < bd then
						best, bd = id, d
					end
				end
			end
			if not best then
				return hp / max
			end
			EnemySim.damage(sim, best, dps / 30, 1, hero.x, hero.z)
		end
		return hp / max
	end

	test("Hit feel: a level-matched solo hero keeps half its health through a normal mission wave", function()
		local worstNow, worstOld = 1, 1
		for _, level in { 3, 10, 20, 40 } do
			for i, list in WAVES do
				local now = wave(list, level, Config.Story.waveCap.dmg, true)
				local old = wave(list, level, 0.7, false)
				worstNow = math.min(worstNow, now)
				worstOld = math.min(worstOld, old)
				check(now >= 0.5, string.format("L%d wave %d: %.0f%% health left", level, i, now * 100))
				check(now >= old, string.format("L%d wave %d: no worse than before", level, i))
			end
		end
		check(worstOld < 0.5, string.format("the old numbers left as little as %.0f%%", worstOld * 100))
		print(
			string.format(
				"  hit feel sim: worst health left %.0f%% (was %.0f%%)",
				worstNow * 100,
				worstOld * 100
			)
		)
	end)

	test("Hit feel: the hurt grace and the slide and roll dodge windows", function()
		local max = 1000
		local d1, u1 = HitFeel.grace(F, 0, 10, 200, max)
		check(d1 == 200 and u1 == 10 + F.grace.time, "a heavy hit lands whole and opens the grace")
		local d2, u2 = HitFeel.grace(F, u1, 10.2, 200, max)
		check(
			d2 == 200 * F.grace.mult and u2 == u1,
			"hits in the grace land at its share and never extend it"
		)
		local d3, u3 = HitFeel.grace(F, u1, 10 + F.grace.time + 0.01, 50, max)
		check(d3 == 50 and u3 == u1, "a light hit after it is whole and opens none")
		local ok, untilT = HitFeel.evade(F, "slide", -math.huge, 5)
		check(ok and untilT == 5 + F.evade.slide, "a slide dodges for its window")
		check(not (HitFeel.evade(F, "roll", 5, 5 + F.evade.cooldown * 0.5)), "at most once every cooldown")
		check((HitFeel.evade(F, "roll", 5, 5 + F.evade.cooldown)), "a roll after the cooldown dodges")
		check(not (HitFeel.evade(F, "flip", -math.huge, 5)), "only slides and rolls")
	end)

	test("Hit feel: the wiring (wire kinds, MoveEvade, grace, the HUD, the renderer's poses)", function()
		local S = "src/server/Services/"
		local CL = "src/client/"
		check(Remotes.MoveEvade ~= nil and Remotes.MoveEvade.dir == "C2S", "MoveEvade remote")
		check(has(S .. "EnemyService.luau", "EnemyService.REACT, EnemyService.TELL = 20, 21"), "wire kinds")
		check(has(CL .. "Controllers/CombatClient.luau", "local REACT, TELL = 20, 21"), "client kinds match")
		check(has(S .. "MoveGuard.luau", "HitFeel.evade("), "the server times the dodges")
		check(has(S .. "HeroService.luau", "HitFeel.grace("), "the hurt grace on the server")
		check(has(S .. "CombatService.luau", "EnemyService.juggle("), "hits in the air juggle")
		check(
			has(CL .. "Controllers/CombatClient.luau", "HitFeel.stop("),
			"the device spends the stop bucket"
		)
		check(has(CL .. "Controllers/CombatClient.luau", "CameraController.kick("), "the camera kicks")
		check(
			has(CL .. "Controllers/CombatClient.luau", 'Net.send("MoveEvade"'),
			"slides and rolls send dodges"
		)
		check(has(CL .. "init.client.luau", "ComboHud.init()"), "the combo HUD starts")
		check(has(CL .. "Fx/FinisherFx.luau", '"waveClear"'), "the wave clear finisher plays")
		for _, needle in
			{ "EnemyRenderer.react(", "EnemyRenderer.tell(", "local function pieces(", "wearSmoke(" }
		do
			check(
				has(CL .. "Controllers/EnemyRenderer.luau", needle)
					or has(CL .. "Controllers/CombatClient.luau", needle),
				needle
			)
		end
		check(
			has(CL .. "Controllers/CameraController.luau", "function CameraController.kick("),
			"kick exists"
		)
	end)
end
