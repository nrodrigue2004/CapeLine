-- The twenty-seventh polish pass (2026-11-26): the robots' AI, how fights with them feel and read (Shared.EnemySim's
-- brains, sea robots and torpedoes, EnemyService, EnemyRenderer's telegraphs, Config.Enemies). No new feature, no save
-- change. #0 is the table test: (a) every big robot attack's wind-up against a phone player's reaction and the run out
-- of it (Config.Enemies.telegraph), (b) one robot of each kind against a hero of each archetype at levels 1, 15 and 40
-- (its damage a second and the seconds it takes to down that hero), (c) how a pack's targets spread over three heroes.
-- BALANCE_REPORT=1 prints the tables. The list is notes/Polish Pass.md ("Twenty-seventh pass"); the Studio checks are
-- notes/Tasks.md 2800-2849. Called from tests/run.luau:
--   require("./polish_pass27_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 27" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local EnemySim = require("../src/shared/EnemySim")
	local Formulas = require("../src/shared/Formulas")
	local KnockRules = require("../src/shared/KnockRules")
	local SlabRules = require("../src/shared/SlabRules")
	local Sim = require("./balance_sim")
	local E = Config.Enemies
	local TG = E.telegraph
	local REPORT = process.env.BALANCE_REPORT == "1"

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

	-- a flat street at 0 with optional boxes { x0, x1, z0, z1, top }
	local function newSim(boxes: { { number } }?): any
		return EnemySim.new(Config, {
			heightAt = function(x: number, z: number): number
				if boxes then
					for _, b in boxes do
						if x >= b[1] and x <= b[2] and z >= b[3] and z <= b[4] then
							return b[5]
						end
					end
				end
				return 0
			end,
		})
	end
	local function run(sim: any, heroes: { any }, from: number, to: number, onEvent: ((any) -> ())?): number
		local t = from
		while t < to do
			t += 0.05
			EnemySim.step(sim, t, heroes)
			for _, ev in EnemySim.drainEvents(sim) do
				if onEvent then
					onEvent(ev)
				end
			end
		end
		return t
	end
	local function hero(id: number, x: number, z: number, y: number?): any
		return { id = id, x = x, y = y or 3, z = z, alive = true, lx = 0, lz = -1 }
	end

	---------------------------------------------------------------------------
	-- #0 (a) telegraphs: seconds to spare after a phone player's reaction and the run out of the blow
	---------------------------------------------------------------------------
	local REACH = E.melee.reach
	local function telegraphs(): { { kind: string, move: string, windup: number, need: number, spare: number } }
		local rows = {}
		local function add(kind: string, move: string, windup: number, esc: number, speed: number)
			local need = TG.react + esc / speed
			table.insert(
				rows,
				{ kind = kind, move = move, windup = windup, need = need, spare = windup - need }
			)
		end
		for _, kind in E.order do
			local c = E[kind]
			if c and c.on ~= false and c.ai then
				local run = if c.sea then TG.swim else TG.run
				local stand = (c.attackRange or 6) * 0.5
				if c.slam and c.slam.windup then
					add(kind, "slam", c.slam.windup, c.slam.radius + REACH - stand, run)
				end
				if c.sweep and c.sweep.windup then
					add(kind, "sweep", c.sweep.windup, c.sweep.radius + REACH - stand, run)
				end
				if c.lunge and c.lunge.windup and c.lunge.width then
					add(kind, "lunge", c.lunge.windup, c.lunge.width + REACH, run)
				end
				if c.dive then
					add(kind, "dive", c.dive.windup, c.dive.radius, run)
				end
				if c.charge and c.charge.windup then
					add(kind, "charge", c.charge.windup, c.charge.width + REACH, run)
				end
				if c.hook and c.hook.shotSpeed then
					local hk = c.hook
					add(kind, "hook", (hk.windup or 0) + hk.min / hk.shotSpeed, hk.shotRadius, run)
				end
				if c.net then
					local n = c.net
					add(kind, "net", (n.windup or 0) + c.orbit.min / n.shotSpeed, n.shotRadius, run)
				end
				if c.grenade then
					add(kind, "grenade", c.grenade.flight, c.grenade.radius, run)
				end
				if c.ai == "sniper" and c.aim then
					-- the laser is the cue: a hero moving by the time the aim locks is clear of the round
					add(kind, "aim", c.aim.time - c.aim.lock, 0, run)
				end
			end
		end
		return rows
	end

	test(
		"Polish pass 27 #0a: every big robot attack shows long enough to react and get out on a phone",
		function()
			local rows = telegraphs()
			check(#rows >= 20, "the table has the robots' big attacks")
			if REPORT then
				print("\nPass 27 telegraphs (react " .. TG.react .. " s, run " .. TG.run .. "):")
				print(string.format("%-16s %-8s %6s %6s %6s", "robot", "move", "windup", "need", "spare"))
				for _, r in rows do
					print(
						string.format(
							"%-16s %-8s %6.2f %6.2f %6.2f",
							r.kind,
							r.move,
							r.windup,
							r.need,
							r.spare
						)
					)
				end
			end
			for _, r in rows do
				check(r.spare >= -1e-9, string.format("%s %s: %.2f s short", r.kind, r.move, -r.spare))
			end
			-- the shockwave is jumped, not outrun: its wind-up leaves the reaction and a jump's rise
			for _, kind in E.order do
				local w = E[kind] and E[kind].shockwave
				if w then
					check(w.windup - TG.react >= 0.5, kind .. " shockwave leaves time to jump")
				end
			end
			-- a Sniper's locked round clears a hero who keeps moving
			for _, kind in E.order do
				local c = E[kind]
				if c and c.ai == "sniper" and c.aim then
					local flight = c.keep.min / c.fire.shotSpeed
					check(
						(c.aim.lock + flight) * TG.run >= c.fire.shotRadius,
						kind .. " round dodged on the move"
					)
				end
			end
		end
	)

	---------------------------------------------------------------------------
	-- #0 (b) robot damage on each archetype at levels 1, 15 and 40
	---------------------------------------------------------------------------
	local dpsCache: { [string]: number } = {}
	local function dps20(kind: string): number
		if dpsCache[kind] then
			return dpsCache[kind]
		end
		local cfg = E[kind]
		local sim = EnemySim.new(Config, {
			heightAt = function(x: number, _z: number): number
				return if cfg.sea and x > -1000 then -40 else 0
			end,
			water = function(_x: number, y: number, _z: number): boolean
				return cfg.sea == true and y < Config.World.coast.waterY
			end,
		})
		local y0 = if cfg.sea then -30 else (if cfg.ai == "flyer" then 30 else 0)
		local ok, e = pcall(EnemySim.spawn, sim, kind, 0, y0, 0, 20)
		local total = 0
		if ok and e then
			local dist = if cfg.ai == "sniper" then 80 else 30
			local hy = if cfg.hunter then 28 elseif cfg.sea then -36 else 3
			local h = { id = 1, x = 0, y = hy, z = -dist, alive = true, lx = 0, lz = 1 }
			local t = 0
			while t < 30 do
				t += 0.1
				EnemySim.step(sim, t, { h })
				for _, ev in EnemySim.drainEvents(sim) do
					if ev.k == "hit" and ev.hero == 1 then
						total += ev.damage
					end
				end
			end
		end
		dpsCache[kind] = total / 30
		return dpsCache[kind]
	end
	local LEVELS = { 1, 15, 40 }
	local function hpOf(classId: string, L: number): number
		local vit = if L <= 1 then 0 else Sim.gear(Config, L).Vitality
		return Formulas.health(Config, L, vit, classId)
	end
	local classes = {}
	for id, c in Config.Classes do
		if type(c) == "table" and c.healthMult then
			table.insert(classes, id)
		end
	end
	table.sort(classes)
	-- the grunts and veterans of the street (the elites and side quest villains are fought with a script's hpMult)
	local function street(kind: string): boolean
		local c = E[kind]
		return c.on ~= false and not c.miniBoss and not c.boss and not c.fake and not c.twin and c.hp < 1000
	end

	test(
		"Polish pass 27 #0b: one robot downs a hero of any archetype in a fair time at levels 1, 15 and 40",
		function()
			local S = E.scale
			local lines = {}
			for _, kind in E.order do
				if E[kind] and street(kind) then
					local d = dps20(kind) * (E[kind].pack or 1) -- a pack comes together: all its hits
					check(d > 0, kind .. " deals damage")
					local row = { string.format("%-14s", kind) }
					local first: number? = nil
					for _, L in LEVELS do
						local dl = d * (S.dmgBase + S.dmgPerLevel * L) / (S.dmgBase + S.dmgPerLevel * 20)
						local lo, hi = math.huge, 0
						for _, cid in classes do
							local t = hpOf(cid, L) / dl
							lo, hi = math.min(lo, t), math.max(hi, t)
						end
						first = first or lo
						-- threatening (a lone robot is never harmless) but fair (none downs the frailest hero in under 15 s)
						check(
							lo >= 15,
							string.format("%s L%d downs the frailest hero in %.1f s", kind, L, lo)
						)
						check(
							hi <= 300,
							string.format("%s L%d still a threat (%.0f s on the toughest)", kind, L, hi)
						)
						-- and about as dangerous at 40 as at 1 (pass 23's toughness curve kept the hits on the health curve)
						check(
							lo / (first :: number) >= 0.6 and lo / (first :: number) <= 1.6,
							kind .. " level drift"
						)
						table.insert(row, string.format("L%d %5.1f/s %4.0f-%4.0f s", L, dl, lo, hi))
					end
					table.insert(lines, table.concat(row, "  "))
				end
			end
			if REPORT then
				print(
					"\nPass 27 one robot on a hero (damage a second; seconds to down the frailest-toughest archetype):"
				)
				for _, l in lines do
					print(l)
				end
			end
		end
	)

	---------------------------------------------------------------------------
	-- #0 (c) a pack over three heroes
	---------------------------------------------------------------------------
	local function spread(kind: string, n: number, packAt: { number }): { [number]: number }
		local sim = newSim()
		local heroes = { hero(1, 0, 0), hero(2, 30, 0), hero(3, 15, 26) }
		for i = 1, n do
			local a = i / n * math.pi * 2
			EnemySim.spawn(sim, kind, packAt[1] + math.cos(a) * 6, 0, packAt[2] + math.sin(a) * 6, 10)
		end
		run(sim, heroes, 0, 8)
		local count = { [1] = 0, [2] = 0, [3] = 0 }
		for _, e in sim.enemies do
			if e.target then
				count[e.target] = (count[e.target] or 0) + 1
			end
		end
		return count
	end

	test("Polish pass 27 #0c: a pack spreads over three heroes, wherever it comes from", function()
		local lines = {}
		for _, kind in { "SneakBot", "BruteBot", "NullSentinel", "Grappler", "Mimic" } do -- (a Burglar Bot runs by design)
			for _, at in { { 15, 9 }, { -40, 0 }, { 15, 60 } } do
				local c = spread(kind, 6, at)
				local most, heroesOn = 0, 0
				for _, n in c do
					most = math.max(most, n)
					heroesOn += if n > 0 then 1 else 0
				end
				check(
					heroesOn >= 2,
					string.format("%s from %d,%d: on %d heroes", kind, at[1], at[2], heroesOn)
				)
				check(most <= 4, string.format("%s from %d,%d: %d on one hero", kind, at[1], at[2], most))
				table.insert(
					lines,
					string.format("%-13s from %4d,%3d: %d / %d / %d", kind, at[1], at[2], c[1], c[2], c[3])
				)
			end
		end
		if REPORT then
			print("\nPass 27 six robots over three heroes 30 studs apart (targets after 8 s):")
			for _, l in lines do
				print(l)
			end
		end
	end)

	---------------------------------------------------------------------------
	-- the fixes
	---------------------------------------------------------------------------
	test("Polish pass 27 #1: a robot turns to the hero hurting it, never mid wind-up", function()
		local sim = newSim()
		local b = EnemySim.spawn(sim, "BruteBot", 0, 0, 0, 10) :: any
		local a, h2 = hero(1, 0, -6), hero(2, 14, 0)
		local t = run(sim, { a, h2 }, 0, 1)
		check(b.target == 1, "on the nearest hero first")
		-- hero 2 hits it hard while hero 1 stands by
		for _ = 1, 6 do
			t = run(sim, { a, h2 }, t, t + 0.5)
			EnemySim.damage(sim, b.id, b.maxHealth * 0.05, 2, h2.x, h2.z)
		end
		check(b.target == 2, "turned to the hero hurting it")
		-- a robot in a wind-up finishes its slam where it was shown
		local s2 = newSim()
		local b2 = EnemySim.spawn(s2, "BruteBot", 0, 0, 0, 10) :: any
		local t2 = run(s2, { a, h2 }, 0, 0.5)
		b2.windupUntil = s2.now + 5
		b2.aggroAt = 0
		EnemySim.damage(s2, b2.id, b2.maxHealth * 0.3, 2, h2.x, h2.z)
		run(s2, { a, h2 }, t2, t2 + 1)
		check(b2.target == 1, "kept its hero through the wind-up")
		check(EnemySim.striking(b2, s2.now), "striking while winding up")
	end)

	test(
		"Polish pass 27 #2: one sweep through an idle pack never puts more than the cap on one hero",
		function()
			local sim = newSim()
			local ids = {}
			for i = 1, 10 do
				local a = i / 10 * math.pi * 2
				local e = EnemySim.spawn(sim, "BurglarBot", math.cos(a) * 200, 0, math.sin(a) * 200, 5) :: any
				e.state = EnemySim.CHASE
				table.insert(ids, e.id)
			end
			for _, id in ids do
				EnemySim.damage(sim, id, 1, 1, 0, 0)
				local e = sim.byId[id]
				if e and e.target then
					e.state = EnemySim.CHASE
				end
			end
			local on = 0
			for _, e in sim.enemies do
				on += if e.target == 1 then 1 else 0
			end
			check(
				on <= E.caps.attackingOneHero,
				string.format("%d on the hero (cap %d)", on, E.caps.attackingOneHero)
			)
			check(on == E.caps.attackingOneHero, "the cap's worth still turn on it")
		end
	)

	test("Polish pass 27 #3: a taunt holds a robot on the tank after it ends", function()
		local sim = newSim()
		local b = EnemySim.spawn(sim, "BruteBot", 0, 0, 0, 10) :: any
		local tank, dps = hero(1, 0, -6), hero(2, 8, 0)
		local t = run(sim, { tank, dps }, 0, 0.2)
		-- the damage dealer has been hitting it; then the tank taunts
		EnemySim.damage(sim, b.id, b.maxHealth * 0.1, 2, dps.x, dps.z)
		EnemySim.applyStatus(sim, b.id, "taunt", 1, { src = 1 })
		t = run(sim, { tank, dps }, t, t + 1.5)
		check(b.target == 1, "on the tank through the taunt")
		-- after the taunt a little more from the damage dealer does not pull it off
		EnemySim.damage(sim, b.id, b.maxHealth * 0.03, 2, dps.x, dps.z)
		b.aggroAt = 0
		run(sim, { tank, dps }, t, t + 2)
		check(b.target == 1, "stays on the tank once the taunt ends")
	end)

	test("Polish pass 27 #4: the threat row is kept, not made again every hit", function()
		local sim = newSim()
		local b = EnemySim.spawn(sim, "BruteBot", 0, 0, 0, 10) :: any
		EnemySim.damage(sim, b.id, 10, 1, 0, -5)
		local row = b.threat[1]
		EnemySim.damage(sim, b.id, 10, 1, 0, -5)
		check(b.threat[1] == row, "same row")
		check(math.abs(row[1] - 20 * (1 - (b.cfg.mitigation or 0))) < 0.5, "and it adds up")
	end)

	test("Polish pass 27 #5: the leash: no endless chase, no running home mid-fight", function()
		local L = E.caps.leash
		local sim = newSim()
		local r = EnemySim.spawn(sim, "BruteBot", 0, 0, 0, 10) :: any
		local h = hero(1, 0, -20)
		local t = run(sim, { h }, 0, 0.5)
		check(r.target == 1, "chasing")
		-- the hero walks away at the robot's own speed: it follows until the leash
		local far = 0
		while t < 60 do
			h.z -= r.cfg.speed * 0.05
			t = run(sim, { h }, t, t + 0.05)
			far = math.max(far, math.sqrt(r.x * r.x + r.z * r.z))
		end
		check(r.target == nil, "let go")
		check(far <= L.range + 25, string.format("followed %.0f studs from home", far))
		check(math.sqrt(r.x * r.x + r.z * r.z) <= L.back + 1, "walked home")
		check(r.health == r.maxHealth, "nothing refilled or lost")
		-- a robot being hit never leashes
		local s2 = newSim()
		local r2 = EnemySim.spawn(s2, "BruteBot", 0, 0, 0, 10) :: any
		local h2 = hero(1, 0, -20)
		local t2 = run(s2, { h2 }, 0, 0.5)
		local steps = 0
		while t2 < 40 do
			h2.z -= r2.cfg.speed * 0.05
			t2 = run(s2, { h2 }, t2, t2 + 0.05)
			steps += 1
			if steps % 40 == 0 then
				EnemySim.damage(s2, r2.id, 1, 1, h2.x, h2.z) -- a ranged hero plinks it every 2 s
			end
		end
		check(r2.target == 1, "a robot being hit fights on past the leash")
		-- one walking home turns round when hit
		local s3 = newSim()
		local r3 = EnemySim.spawn(s3, "BruteBot", 0, 0, 0, 10) :: any
		local h3 = hero(1, 0, -260)
		r3.x, r3.z = 0, -240
		r3.target = 1
		local t3 = run(s3, { h3 }, 0, 0.3)
		check((r3 :: any).homing ~= nil and r3.target == nil, "past the leash and not hurt: walking home")
		EnemySim.damage(s3, r3.id, 5, 1, h3.x, h3.z)
		run(s3, { h3 }, t3, t3 + 0.5)
		check((r3 :: any).homing == nil and r3.target == 1, "hit on the way back: fights")
		-- a twin hunts its hero, a boss holds its ground: neither leashes
		local tw = EnemySim.spawnTwin(newSim(), "Fire", 0, 0, 0, 10) :: any
		if tw then
			check(not EnemySim.leashes(tw), "a twin never leashes")
		end
		check(not EnemySim.leashes({ cfg = { speed = 10 }, boss = true }), "a mission boss never leashes")
	end)

	test(
		"Polish pass 27 #6: a Grappler's hook and an Interceptor's net show a tell first; a stun cuts it",
		function()
			local G = E.Grappler.hook
			check(G.windup >= 0.5, "hook tell")
			local sim = newSim()
			local g = EnemySim.spawn(sim, "Grappler", 0, 0, 0, 5) :: any
			g.nextSpecial = 0
			local h = hero(1, 0, -30)
			local tellAt, shotAt
			run(sim, { h }, 0, 2, function(ev)
				if ev.k == "tell" and ev.e == g.id and not tellAt then
					tellAt = sim.now
					check(
						ev.hero == 1 and math.abs(ev.t - G.windup) < 1e-6,
						"the tell names its hero and time"
					)
				elseif ev.k == "shot" and ev.style == 3 and not shotAt then
					shotAt = sim.now
				end
			end)
			check(tellAt ~= nil and shotAt ~= nil, "tell then hook")
			check(
				shotAt - tellAt >= G.windup - 0.06,
				string.format("hook %.2f s after the tell", shotAt - tellAt)
			)
			-- a stun in the wind-up: no hook
			local s2 = newSim()
			local g2 = EnemySim.spawn(s2, "Grappler", 0, 0, 0, 5) :: any
			g2.nextSpecial = 0
			local shots = 0
			local t2 = run(s2, { h }, 0, 0.2)
			check(g2.move == "hook", "winding up")
			EnemySim.applyStatus(s2, g2.id, "stun", 0.5)
			run(s2, { h }, t2, t2 + 1.5, function(ev)
				if ev.k == "shot" and ev.style == 3 then
					shots += 1
				end
			end)
			check(shots == 0, "a stun in the wind-up cuts the hook")
			-- the net
			local N = E.Interceptor.net
			check(N.windup >= 0.5, "net tell")
			local s3 = newSim()
			local it = EnemySim.spawn(s3, "Interceptor", 0, 40, 0, 5) :: any
			local flier = hero(2, 0, -20, 45)
			local t3 = run(s3, { flier }, 0, 1)
			it.nextSpecial = 0
			local nTell, nShot
			run(s3, { flier }, t3, t3 + 2, function(ev)
				if ev.k == "tell" and ev.e == it.id and not nTell then
					nTell = s3.now
				elseif ev.k == "shot" and ev.style == 2 and not nShot then
					nShot = s3.now
				end
			end)
			check(
				nTell ~= nil and nShot ~= nil and nShot - nTell >= N.windup - 0.06,
				"the net comes after its tell"
			)
			-- a real hit (a flinch) in the net's wind-up cuts it
			local s4 = newSim()
			local it4 = EnemySim.spawn(s4, "Interceptor", 0, 40, 0, 5) :: any
			local t4 = run(s4, { flier }, 0, 1)
			it4.nextSpecial = 0
			t4 = run(s4, { flier }, t4, t4 + 0.15)
			check(it4.move == "net", "net wind-up")
			EnemySim.damage(s4, it4.id, it4.maxHealth * 0.2, 2, 0, -10)
			local nets = 0
			run(s4, { flier }, t4, t4 + 1, function(ev)
				if ev.k == "shot" and ev.style == 2 then
					nets += 1
				end
			end)
			check(nets == 0, "a real hit cuts the net")
		end
	)

	test(
		"Polish pass 27 #7: the Warden's sweep and the Sneak Bot's lunge give a phone player time",
		function()
			check(E.NullSentinel.sweep.windup >= 0.7, "Warden sweep 0.7 s")
			check(E.SneakBot.lunge.windup >= 0.75, "Sneak Bot lunge 0.75 s")
		end
	)

	test("Polish pass 27 #8: no aim and no blow through a building", function()
		-- a 40-stud building between a Sniper and its hero
		local wall = { { -10, 10, -50, -40, 40 } }
		local sim = newSim(wall)
		local sn = EnemySim.spawn(sim, "Sniper", 0, 0, 0, 5) :: any
		sn.nextSpecial = 0
		local h = hero(1, 0, -90)
		local aims = 0
		run(sim, { h }, 0, 3, function(ev)
			if ev.k == "aim" then
				aims += 1
			end
		end)
		check(aims == 0, "no laser through the building")
		-- in the open it aims
		local s2 = newSim()
		local sn2 = EnemySim.spawn(s2, "Sniper", 0, 0, 0, 5) :: any
		sn2.nextSpecial = 0
		local a2 = 0
		run(s2, { h }, 0, 3, function(ev)
			if ev.k == "aim" then
				a2 += 1
			end
		end)
		check(a2 >= 1, "aims in the open")
		-- a Brute's slam does not reach round a wall: the hero behind a thin wall 6 studs off
		local s3 = newSim({ { -8, 8, -4.5, -3.5, 30 } })
		local b = EnemySim.spawn(s3, "BruteBot", 0, 0, 0, 5) :: any
		local behind, front = hero(1, 0, -7), hero(2, 0, 6)
		b.target = 2
		b.nextMelee = 0
		local hit1, hit2 = 0, 0
		run(s3, { behind, front }, 0, 2, function(ev)
			if ev.k == "hit" then
				if ev.hero == 1 then
					hit1 += 1
				elseif ev.hero == 2 then
					hit2 += 1
				end
			end
		end)
		check(hit2 >= 1, "the slam lands in the open")
		check(hit1 == 0, "and not through the wall")
		check(EnemySim.lineClear(newSim(), 0, 3, 0, 0, 3, -100), "an open line")
	end)

	test("Polish pass 27 #9: heavy robots fly short, small ones far", function()
		local W = E.knockWeight
		check(EnemySim.knockWeight(Config, E.BruteBot) == W.heavy, "a Brute Bot is heavy")
		check(EnemySim.knockWeight(Config, E.Swarmer) == W.small, "a Swarmer is small")
		check(EnemySim.knockWeight(Config, E.BurglarBot) == 1, "a Burglar Bot as before")
		local K = Config.Combat.knock
		local plain = KnockRules.plan(K, "strike", {})
		local heavy = KnockRules.plan(K, "strike", { weight = W.heavy })
		check(math.abs(heavy.dist - plain.dist * W.heavy) < 1e-6, "distance x weight")
		check(math.abs(heavy.lift - plain.lift * W.heavy) < 1e-6, "arc x weight")
		check(heavy.speed == plain.speed, "same speed")
		local mb = KnockRules.plan(K, "strike", { weight = W.heavy, miniBoss = true })
		check(math.abs(mb.dist - plain.dist * K.miniBoss) < 1e-6, "mini bosses keep their own rule")
		check(
			has(SV .. "CombatService.luau", "weight = EnemySim.knockWeight(Config, e.cfg)"),
			"hits pass the weight"
		)
	end)

	test("Polish pass 27 #10: robots on foot walk into a real hole after a hero and back out", function()
		local S = Config.Destruction.ground.slab
		local G = Config.Destruction.ground
		local c = { x = 0, y = 0, z = 0, r = 10, ground = "slab" }
		local h = SlabRules.half(S, c.r)
		check(SlabRules.robotFloor(S, G, c, h + 1, 0) == nil, "outside: nil")
		check(SlabRules.robotFloor(S, G, c, h, 0) == 0, "the rim at the ground")
		local depth = SlabRules.depth(S, G, c)
		check(
			math.abs((SlabRules.robotFloor(S, G, c, 0, 0) :: number) + depth) < 1e-6,
			"the middle at its depth"
		)
		-- in the sim: a hero standing in the pit is reached
		local sim = EnemySim.new(Config, {
			heightAt = function(x: number, z: number): number
				return SlabRules.robotFloor(S, G, c, x, z) or 0
			end,
		})
		local sn = EnemySim.spawn(sim, "SneakBot", 30, 0, 4, 5) :: any
		local pit = hero(1, 0, 0, -depth + 3)
		local hits = 0
		run(sim, { pit }, 0, 12, function(ev)
			if ev.k == "hit" and ev.e == sn.id then
				hits += 1
			end
		end)
		check(hits >= 1, "a Sneak Bot walks down and strikes the hero in the hole")
		check(sn.y - EnemySim.halfHeight(sn.cfg) < -1, "it stands in the pit")
		check(has(SV .. "CraterService.luau", "function CraterService.holeFloor"), "the server's holes")
		check(
			has(SV .. "EnemyService.luau", "groundHole and groundHole(x, z)"),
			"the robots' heights read them"
		)
		check(
			has("src/server/init.server.luau", "EnemyService.useHoles(CraterService.holeFloor)"),
			"wired at boot"
		)
	end)

	test("Polish pass 27 #11: a fallen building's rubble is a slope, not a wall", function()
		check(Config.Destruction.rubble.slope < 2.5, "under the robots' step")
		check(has(SV .. "CityBuilder.luau", "math.min(ex, ez) * (R.slope or math.huge)"), "the heap slopes")
	end)

	test("Polish pass 27 #12: a site's walking robots come down on its floor, never a roof", function()
		check(has(SV .. "SiteKit.luau", "local function floorSpot("), "floorSpot")
		check(has(SV .. "SiteKit.luau", "x, z = floorSpot(pos, x, z, a, r, avoid)"), "used for walkers")
		check(E.spawnStep == 2.5, "a kerb")
		check(
			has(SV .. "EnemyService.luau", "e.homeX, e.homeY, e.homeZ = e.x, e.y, e.z;"),
			"placed robots live there"
		)
	end)

	test("Polish pass 27 #13: wind-up markers end with the wind-up and read on a phone", function()
		check(has("src/client/Fx/CombatFx.luau", "live: (() -> boolean)?\n)"), "warn takes live")
		check(
			has("src/client/Controllers/CombatClient.luau", "ev[9], windingUp(ev[2]))"),
			"robots pass their windup"
		)
		local W = Config.Fx.robots.warn
		check(W and W.neon and W.outline <= 0.35, "a bright edge")
	end)

	test("Polish pass 27 #14: no per-think closure, no candidate rows for robot blocks", function()
		check(not has("src/shared/EnemySim.luau", "local function inAir("), "no closure a think")
		check(
			not has("src/shared/EnemySim.luau", "for _, sign in { e.orbitDir, -e.orbitDir } do"),
			"no table a dash"
		)
		check(
			has(SV .. "BlockService.luau", "for _, e in EnemyService.robots() do"),
			"BlockService reads the sim"
		)
		-- 90 robots round 30 heroes: the step makes no new table per think (closures, threat rows)
		local sim = newSim()
		local heroes = {}
		for i = 1, 30 do
			table.insert(heroes, hero(i, (i % 6) * 40, (i // 6) * 40))
		end
		for i = 1, 90 do
			EnemySim.spawn(
				sim,
				if i % 3 == 0 then "Interceptor" else "BurglarBot",
				(i % 10) * 25,
				0,
				(i // 10) * 25,
				10
			)
		end
		local t = run(sim, heroes, 0, 1)
		local t0 = os.clock()
		run(sim, heroes, t, t + 2)
		local ms = (os.clock() - t0) * 1000 / 40
		if REPORT then
			print(string.format("\nPass 27: 90 robots round 30 heroes, %.2f ms a 20 Hz step", ms))
		end
		check(ms < 8, string.format("%.2f ms a step", ms))
	end)

	test("Polish pass 27 #15: a stalking Mimic counts toward its hero's robots", function()
		local sim = newSim()
		local m = EnemySim.spawn(sim, "Mimic", 0, 0, 0, 5) :: any
		m.target = 1
		check(m.disguised and m.state == EnemySim.PATROL, "disguised, walking as a citizen")
		check((EnemySim.attackTally(sim, nil :: any)[1] or 0) == 1, "in the tally")
		check(EnemySim.attackersOf(sim, 1, nil :: any) == 1, "and in attackersOf")
	end)
end
