-- Duels (nate 2026-12-18: enemy superheroes "should fight like they have the camera too ... keep in mind all the
-- different outcomes, and the destruction around them. shouldnt glitch out on any destruction and should cause their
-- own destruction. make them smart"): the duel brain's kit, choices, fairness, outcomes, destruction and safety in
-- the wreckage. Called from tests/run.luau. ONLY="Duel" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local EnemySim = require("../src/shared/EnemySim")
	local DuelBrain = require("../src/shared/DuelBrain")
	local DuelSim = require("../src/shared/DuelSim")
	local BossSim = require("../src/shared/BossSim")
	local Rng = require("../src/shared/Rng")

	local FAKES =
		{ "Radiant", "Bulwark", "Skylance", "HeadmasterHalo", "Redline", "MasqueARade", "CaptainBrine" }

	-- one duelist against heroes for `secs`, calling fn(ev, t) per event; heroFn(t, heroes) moves the heroes
	local function fight(opts: any)
		local sim = EnemySim.new(Config, opts.simOpts or {})
		local cfg = Config.Enemies[opts.kind]
		local y = if cfg.ai == "flyer" then 12 else EnemySim.halfHeight(cfg)
		local e = EnemySim.spawn(
			sim,
			opts.kind,
			opts.x or 0,
			y + (opts.y0 or 0),
			opts.z or 0,
			opts.level or 20
		) :: any
		EnemySim.makeDuelist(sim, e.id, opts.duel)
		local heroes = opts.heroes
		local t = 0
		while t < (opts.secs or 30) and e.alive do
			t += 1 / 30
			if opts.heroFn then
				opts.heroFn(t, heroes, sim, e)
			end
			EnemySim.step(sim, t, heroes)
			for _, ev in EnemySim.drainEvents(sim) do
				if opts.fn then
					opts.fn(ev, t, e)
				end
			end
			if opts.tick then
				opts.tick(t, sim, e)
			end
		end
		return sim, e
	end

	local function dpsOf(kind: string, level: number): number
		local hero = { id = 1, x = 0, y = 3, z = -30, alive = true, lx = 0, lz = 1 }
		local total = 0
		fight({
			kind = kind,
			level = level,
			heroes = { hero },
			secs = 60,
			fn = function(ev)
				if ev.k == "hit" and ev.hero == 1 then
					total += ev.damage
				end
			end,
		})
		return total / 60
	end

	test("Duel: every enemy hero gets a kit from its power path and its own signature moves", function()
		for _, kind in FAKES do
			local cfg = Config.Enemies[kind]
			check(DuelSim.wants(Config, cfg), kind .. " fights on the duel brain")
			local kit = DuelBrain.kit(Config, cfg)
			local kinds = {}
			for _, m in kit.moves do
				kinds[m.kind] = true
			end
			check(kinds.shot and kinds.blast, kind .. " can poke from range and clear room round it")
			check(kit.super ~= nil and kit.super.num ~= nil, kind .. " has its path's super")
		end
		check(not DuelSim.wants(Config, Config.Enemies.Bramblebeast), "a creature keeps its own brain")
		check(not DuelSim.wants(Config, Config.Enemies.SparkDrone), "a plain robot keeps its own brain")
		local function has(kind: string, move: string): boolean
			for _, m in DuelBrain.kit(Config, Config.Enemies[kind]).moves do
				if m.kind == move then
					return true
				end
			end
			return false
		end
		check(has("Radiant", "drop"), "Radiant keeps its dive (a drop)")
		check(has("Bulwark", "rush") and has("Bulwark", "blast"), "Bulwark keeps its charge and its slam")
		local spear = false
		for _, m in DuelBrain.kit(Config, Config.Enemies.Skylance).moves do
			spear = spear or (m.kind == "shot" and m.aim == true)
		end
		check(spear, "Skylance keeps its sighted spear")
		check(DuelBrain.kit(Config, Config.Enemies.Skylance).melee, "Skylance (Swordsman) fights up close")
		-- every path makes a kit with a super
		for _, path in Config.Abilities.sets do
			local kit = DuelBrain.kit(Config, Config.Enemies.Redline, path)
			check(kit.super ~= nil and #kit.moves >= 2, path .. " makes a full kit")
		end
	end)

	test(
		"Duel: a fight runs like a player's: it closes, strikes with tells, moves and circles at its spacing",
		function()
			local hero = { id = 1, x = 0, y = 3, z = -30, alive = true, lx = 0, lz = 1 }
			local tells, swings, hits, moves, dashes, closest = 0, 0, 0, 0, 0, math.huge
			local tellAt: { [number]: number } = {}
			local fair = true
			fight({
				kind = "Skylance",
				heroes = { hero },
				secs = 30,
				fn = function(ev, t, e)
					if
						ev.k == "tell"
						or ev.k == "warn"
						or ev.k == "aim"
						or (ev.k == "travel" and ev.stage == 1)
					then
						tellAt[#tellAt + 1] = t
					end
					if ev.k == "tell" then
						tells += 1
						check(ev.t >= 0.15, "every blow shows its tell first")
					elseif ev.k == "swing" then
						swings += 1
					elseif ev.k == "hit" and ev.melee then
						hits += 1
						local cue = tellAt[#tellAt]
						if not cue or t - cue > 2.5 then
							fair = false -- every blow, ring or rush is shown first
						end
					elseif ev.k == "dash" or ev.k == "travel" then
						dashes += 1
					elseif ev.k == "warn" or ev.k == "aim" then
						moves += 1
					end
				end,
				tick = function(_, _, e)
					local dx, dz = e.x - hero.x, e.z - hero.z
					closest = math.min(closest, math.sqrt(dx * dx + dz * dz))
				end,
			})
			check(closest < 10, "it comes in close: " .. closest)
			check(
				tells >= 4 and swings >= 4 and hits >= 3,
				string.format("combos: %d tells %d swings %d hits", tells, swings, hits)
			)
			check(fair, "no blow lands without a tell before it")
			check(moves >= 1, "it uses its power's moves too")
			check(dashes >= 1, "it dashes like a hero")
		end
	)

	test("Duel: its damage a second sits in the famous fakes' band", function()
		for _, lv in { 5, 20, 40 } do
			local boss = 0
			for id in Config.Boss.bosses do
				local sim = BossSim.new(Config, id, 0, 0, 0, 1e9, lv, 0, Rng.new(5))
				BossSim.step(sim, 6, {})
				local hero = { id = 1, x = 0, y = 3, z = -30, alive = true }
				local total, t = 0, 6
				while t < 66 do
					t += 0.1
					BossSim.step(sim, t, { hero })
					for _, ev in BossSim.drain(sim) do
						if ev.k == "strike" then
							for _, h in ev.hits do
								total += h[2]
							end
						end
					end
				end
				boss = math.max(boss, total / 60)
			end
			local s = Config.Enemies.scale
			local unit = s.dmgBase + s.dmgPerLevel * lv
			for _, kind in { "Radiant", "Bulwark", "Skylance", "Redline" } do
				local d = dpsOf(kind, lv)
				check(
					d > unit * 0.35 and d < boss,
					string.format("L%d %s %.1f a second (unit %.0f, boss %.1f)", lv, kind, d, unit, boss)
				)
			end
		end
	end)

	test("Duel: it reads a hero's attack after a human reaction: blocks, sidesteps and counters", function()
		local hero = { id = 1, x = 0, y = 3, z = -6, alive = true, lx = 0, lz = 1, atk = nil :: number? }
		local blocks, dodges, counters, blockedHits = 0, 0, 0, 0
		local early = false
		local lastAtk = 0
		fight({
			kind = "Skylance",
			level = 45,
			heroes = { hero },
			secs = 40,
			heroFn = function(t, heroes, _sim, e)
				-- the hero swings every 1.2 s and hits the robot from the front 0.25 s after
				if t - lastAtk >= 1.2 then
					lastAtk = t
					heroes[1].atk = t
				end
				heroes[1].x, heroes[1].z = e.x + 5, e.z
			end,
			fn = function(ev, t)
				if ev.k == "duel" and ev.sub == DuelSim.SUB.blockUp then
					blocks += 1
					if hero.atk and t - hero.atk < Config.Duel.tiers[4].react - 0.05 then
						early = true
					end
				elseif ev.k == "duel" and ev.sub == DuelSim.SUB.counter then
					counters += 1
				elseif ev.k == "dash" then
					dodges += 1
				end
			end,
			tick = function(t, sim, e)
				if math.abs(t - lastAtk - 0.6) < 1 / 60 then
					local _, _, _, flag = EnemySim.damage(sim, e.id, 10, 1, hero.x, hero.z)
					if flag == EnemySim.BLOCKED then
						blockedHits += 1
					end
				end
			end,
		})
		check(blocks >= 3, "it blocks some attacks: " .. blocks)
		check(not early, "never before its reaction time")
		check(blockedHits >= 1, "a hit into its guard is blocked: " .. blockedHits)
		check(counters >= 1, "a blocked blow opens its counter: " .. counters)
		check(blocks < 34, "it is not a wall: it misses reads too")
	end)

	test(
		"Duel: it adapts: a hero in the air, a hero in the water, a second hero, losing and winning",
		function()
			-- a ground fighter under a hero 30 studs up shoots; a flier goes up after it
			local hero = { id = 1, x = 0, y = 33, z = -20, alive = true }
			local shots = 0
			fight({
				kind = "Skylance",
				heroes = { hero },
				secs = 15,
				fn = function(ev)
					if ev.k == "shot" then
						shots += 1
					end
				end,
			})
			check(shots >= 2, "a hero in the air: the ground fighter shoots at it: " .. shots)
			local top = 0
			fight({
				kind = "Radiant",
				heroes = { { id = 1, x = 0, y = 60, z = -20, alive = true } },
				secs = 15,
				tick = function(_, _, e)
					top = math.max(top, e.y)
				end,
			})
			check(top > 45, "a flier rises after a hero in the air: " .. top)
			-- a hero in the water: it holds the shore (never walks in) and shoots
			local wet = false
			local shots2 = 0
			fight({
				kind = "Redline",
				simOpts = {
					water = function(x: number, _y: number, _z: number): boolean
						return x > 20
					end,
				},
				heroes = { { id = 1, x = 40, y = 0, z = 0, alive = true } },
				secs = 20,
				fn = function(ev)
					if ev.k == "shot" then
						shots2 += 1
					end
				end,
				tick = function(_, _, e)
					wet = wet or e.x > 20.5
				end,
			})
			check(not wet, "it never wades in after a swimmer")
			check(shots2 >= 2, "it shoots at a swimmer from the shore: " .. shots2)
			-- a second hero: area moves come out more often
			local blasts1, blasts2 = 0, 0
			for pass = 1, 2 do
				local heroes = { { id = 1, x = 0, y = 3, z = -6, alive = true } }
				if pass == 2 then
					table.insert(heroes, { id = 2, x = 5, y = 3, z = -4, alive = true })
				end
				fight({
					kind = "Bulwark",
					heroes = heroes,
					secs = 40,
					heroFn = function(_, hs, _, e)
						hs[1].x, hs[1].z = e.x, e.z - 6
						if hs[2] then
							hs[2].x, hs[2].z = e.x + 5, e.z - 3
						end
					end,
					fn = function(ev)
						if ev.k == "slam" then
							if pass == 1 then
								blasts1 += 1
							else
								blasts2 += 1
							end
						end
					end,
				})
			end
			check(
				blasts2 >= blasts1,
				string.format("two heroes: more area moves (%d >= %d)", blasts2, blasts1)
			)
			-- losing: it backs off for a moment
			local st =
				DuelBrain.new(Config, DuelBrain.kit(Config, Config.Enemies.Skylance), 20, "balanced", 7, 0)
			st.nextThink = 0
			st.retreatReady = 0
			local action = DuelBrain.decide(Config, st, {
				now = 20,
				d = 8,
				dy = 0,
				hp = 0.15,
				thp = 0.9,
				air = false,
				water = false,
				myWater = false,
				allies = 1,
				canMove = true,
				stuck = false,
				los = true,
			})
			check(action == "retreat", "losing: it backs off to catch its breath (" .. action .. ")")
			-- winning against a hero who is low: it presses (more combos than holding back)
			local press, hold = 0, 0
			for k = 1, 200 do
				local s2 = DuelBrain.new(
					Config,
					DuelBrain.kit(Config, Config.Enemies.Skylance),
					20,
					"balanced",
					k,
					0
				)
				s2.nextThink = 0
				local a = DuelBrain.decide(Config, s2, {
					now = 20,
					d = 6,
					dy = 0,
					hp = 0.9,
					thp = 0.2,
					air = false,
					water = false,
					myWater = false,
					allies = 1,
					canMove = true,
					stuck = false,
					los = true,
				})
				if a == "combo" then
					press += 1
				elseif a == "backoff" or a == "strafe" then
					hold += 1
				end
			end
			check(press > hold, string.format("winning: it presses (%d combos, %d holds)", press, hold))
		end
	)

	test("Duel: the super fills from the fight, shows a long warning and smashes what it hits", function()
		local hero = { id = 1, x = 0, y = 3, z = -8, alive = true }
		local warnAt, superAt, smashes = nil :: number?, nil :: number?, 0
		local _, e = fight({
			kind = "Bulwark",
			heroes = { hero },
			secs = 45,
			heroFn = function(_, hs, _, e)
				hs[1].x, hs[1].z = e.x, e.z - 8
			end,
			fn = function(ev, t)
				if ev.k == "duel" and ev.sub == DuelSim.SUB.superWind then
					warnAt = warnAt or t
				elseif ev.k == "duel" and ev.sub == DuelSim.SUB.super then
					superAt = superAt or t
				elseif ev.k == "smash" then
					smashes += 1
					check(ev.dmg > 0 and ev.r > 0, "a smash has its damage and radius")
				end
			end,
		})
		check(warnAt ~= nil and superAt ~= nil, "it fires its super")
		if warnAt and superAt then
			check(superAt - warnAt >= Config.Duel.timing.superWarn - 0.05, "after its full warning")
			check(warnAt >= Config.Duel.meter.firstAfter, "never in its first seconds")
		end
		check(smashes >= 2, "it causes its own destruction: " .. smashes)
		check(e ~= nil, "the fight ran")
	end)

	test("Duel: never glitches in the wreckage: heaps, fallen floors and walls that appear", function()
		-- a city whose ground changes under it: heaps land on it, a tower falls beside it, the floor drops
		local heap: { x: number, z: number, r: number, h: number }? = nil
		local wall: { x0: number, x1: number, z0: number, z1: number, h: number }? = nil
		local floorY = 0
		local function heightAt(x: number, z: number): number
			local y = floorY
			if heap and (x - heap.x) ^ 2 + (z - heap.z) ^ 2 <= heap.r ^ 2 then
				y = math.max(y, heap.h)
			end
			if wall and x >= wall.x0 and x <= wall.x1 and z >= wall.z0 and z <= wall.z1 then
				y = math.max(y, wall.h)
			end
			return y
		end
		local inside, worst = 0, 0
		local hero = { id = 1, x = 0, y = 3, z = -20, alive = true }
		local _, e = fight({
			kind = "Skylance",
			simOpts = { heightAt = heightAt },
			heroes = { hero },
			secs = 40,
			tick = function(t, _sim, e)
				-- the wreckage
				if math.abs(t - 6) < 1 / 60 then
					heap = { x = e.x, z = e.z, r = 6, h = 9 } -- a heap lands on it
				elseif math.abs(t - 12) < 1 / 60 then
					heap = nil
					wall = { x0 = e.x - 8, x1 = e.x + 8, z0 = e.z - 8, z1 = e.z + 8, h = 60 } -- a storey falls on it
				elseif math.abs(t - 18) < 1 / 60 then
					wall = nil
					floorY = -18 -- the floor under the whole fight drops
				elseif math.abs(t - 26) < 1 / 60 then
					floorY = 0 -- a new floor (the next tick it is inside it)
				end
				if e.alive and not e.launch and not e.tv then
					local feet = e.y - EnemySim.halfHeight(e.cfg)
					local over = heightAt(e.x, e.z) - feet
					if over > Config.Duel.safe.stepUp + 0.01 then
						inside += 1
						worst = math.max(worst, over)
					end
				end
			end,
		})
		check(
			inside <= 4,
			string.format(
				"out of the wreckage the tick after each change (%d ticks, worst %.1f)",
				inside,
				worst
			)
		)
		local feet = e.y - EnemySim.halfHeight(e.cfg)
		check(math.abs(feet - heightAt(e.x, e.z)) < 1, "it ends standing on the floor, not on air")
		check(e.duel ~= nil and not e.duel.falling, "and fighting again")
	end)

	test(
		"Duel: a wall between it and its hero: it punches the wall (a smash) and gets round or over it",
		function()
			-- a long wall at z = -10 from x = -30 to 30, 40 high: the hero is behind it
			local function heightAt(x: number, z: number): number
				if z <= -9 and z >= -11 and x >= -30 and x <= 30 then
					return 40
				end
				return 0
			end
			local hero = { id = 1, x = 0, y = 3, z = -24, alive = true }
			local punched, near = false, math.huge
			local through = false
			fight({
				kind = "Redline",
				simOpts = { heightAt = heightAt },
				heroes = { hero },
				secs = 30,
				fn = function(ev)
					if ev.k == "smash" then
						punched = true
					end
				end,
				tick = function(_, _, e)
					local dx, dz = e.x - hero.x, e.z - hero.z
					near = math.min(near, math.sqrt(dx * dx + dz * dz))
					if not e.tv and e.z <= -9.2 and e.z >= -10.8 and math.abs(e.x) < 29 then
						through = true -- inside the wall's thickness
					end
				end,
			})
			check(not through, "it never walks through the wall")
			check(near < 12, "it gets to its hero: " .. near)
			check(punched, "and smashes at what stood in its way")
		end
	)

	test("Duel: two robots set on each other fight it out (the capture scenes)", function()
		local sim = EnemySim.new(Config, {})
		local a = EnemySim.spawn(sim, "Skylance", 0, 3, 0, 20) :: any
		local b = EnemySim.spawn(sim, "Redline", 0, 3, -30, 20) :: any
		check(EnemySim.spar(sim, a.id, b.id), "spar starts")
		local t = 0
		local hurtA, hurtB = a.health, b.health
		while t < 90 and a.alive and b.alive do
			t += 1 / 30
			EnemySim.step(sim, t, {})
			EnemySim.drainEvents(sim)
		end
		check(a.health < hurtA and b.health < hurtB, "both land hits")
		check(not a.alive or not b.alive or t >= 90, "one goes down, or they fight the whole time")
	end)

	test("Duel: the tiers grow with level and nothing is frame perfect", function()
		local prev = nil
		for _, row in Config.Duel.tiers do
			check(row.react >= 0.2, "a human reaction at every tier")
			check(row.aimErr >= 3, "aim error at every tier")
			check(row.block + 0.25 < 1, "it never blocks everything")
			if prev then
				check(row.react <= prev.react and row.block >= prev.block, "harder as levels go up")
			end
			prev = row
		end
		check(DuelBrain.tier(Config, 1) == Config.Duel.tiers[1], "a level 1 duelist is the easiest")
		check(DuelBrain.tier(Config, 50) == Config.Duel.tiers[#Config.Duel.tiers], "a level 50 the hardest")
		for name, p in Config.Duel.personalities do
			check(type(p.press) == "number" and type(p.range) == "number", name .. " is a full personality")
		end
	end)
end
