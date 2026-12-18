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
				fn = function(ev, t)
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

	test("Duel: rivals: a big roster of original heroes and villains in valid catalog looks", function()
		local FakeRules = require("../src/shared/FakeRules")
		local CreatorRules = require("../src/shared/CreatorRules")
		local LookCodec = require("../src/shared/LookCodec")
		local ProfileSchema = require("../src/shared/ProfileSchema")
		local R = Config.Rivals
		local profile = ProfileSchema.default()
		for _, p in CreatorRules.index(Config).list do
			if p.source.kind ~= "pack" and p.source.kind ~= "starter" then
				CreatorRules.grant(profile, p)
			end
		end
		check(#R.order >= 30, "30 or more rivals: " .. #R.order)
		local sides, archetypes, paths, names = {}, {}, {}, {}
		local catalogFaces = {}
		for _, f in Config.CatalogLooks.faces do
			catalogFaces[f[1]] = true
		end
		for _, id in R.order do
			local row = R.roster[id]
			check(row ~= nil, id .. " is on the roster")
			sides[row.side] = (sides[row.side] or 0) + 1
			archetypes[row.archetype] = true
			paths[row.path] = true
			check(not names[row.name], id .. " has its own name")
			names[row.name] = true
			check(Config.Abilities.setName[row.path] ~= nil, id .. " fights with a real power path")
			check(Config.Duel.personalities[row.pers] ~= nil, id .. " has a real personality")
			check(Config.Enemies.EvilTwin.twin.mobility[row.mob] ~= nil, id .. " has a real mobility")
			for _, k in { "intro", "win", "escape" } do
				check(
					type(row[k]) == "string" and #row[k] > 4 and #row[k] < 70,
					id .. " has its " .. k .. " line"
				)
			end
			check(catalogFaces[row.look.pieces.visage] == true, id .. " wears a Roblox catalog face")
			check(
				row.look.pieces.hair ~= nil and row.look.pieces.face == nil,
				id .. " has catalog hair, no drawn face"
			)
			check(row.look.pieces.eyes == nil, id .. " has no drawn eyes")
			local d = FakeRules.dress(Config, id)
			check(
				d ~= nil and d.path == row.path and not d.famous and not d.creature,
				id .. " dresses as itself"
			)
			if d then
				local look = LookCodec.read(d.words)
				local ok, why = CreatorRules.validate(Config, profile, look)
				check(ok, id .. " look validates (" .. tostring(why) .. ")")
				for slot, i in look.pieces do
					if i > 0 then
						local p = CreatorRules.piece(Config, slot, i)
						check(
							p ~= nil and p.source.kind ~= "pack",
							id .. " " .. slot .. " is never a Robux piece"
						)
					end
				end
			end
			local suit = Config.Enemies[if row.fly then R.suits.fly else R.suits.ground]
			check(
				suit.fake and suit.fake.costumed and (suit.ai == "flyer") == row.fly,
				id .. " wears the right suit"
			)
		end
		check((sides.hero or 0) >= 15 and (sides.villain or 0) >= 15, "plenty on both sides")
		for _, a in { "Elemental", "Rogue", "Powerhouse", "Mystic", "Shapeshifter" } do
			check(archetypes[a] == true, "a rival of every archetype: " .. a)
		end
		local n = 0
		for _ in paths do
			n += 1
		end
		check(n >= 20, "many power paths: " .. n)
	end)

	test(
		"Duel: rivals: rare (about once per 20 minutes of free play), never mid-mission or right after a fight",
		function()
			local RivalRules = require("../src/shared/RivalRules")
			local R = Config.Rivals
			check(R.schedule.every >= 15 * 60, "about once per 20 minutes")
			local free = {
				level = 10,
				alive = true,
				inPocket = false,
				inSafehouse = false,
				inCrater = false,
				bossFight = false,
				traveling = false,
				busy = false,
			}
			check(RivalRules.free(R, free), "the open city counts")
			for _, k in { "inPocket", "inSafehouse", "inCrater", "bossFight", "traveling", "busy" } do
				local c = table.clone(free)
				c[k] = true
				check(not RivalRules.free(R, c), k .. " never counts")
			end
			local low = table.clone(free)
			low.level = 1
			check(not RivalRules.free(R, low), "not before its level")
			check(not RivalRules.due(R, 100, R.schedule.firstAfter, 999), "not in a session's first minutes")
			check(not RivalRules.due(R, 2000, 1200, 10), "not right after a fight")
			check(RivalRules.due(R, 2000, 1200, 999), "due after its free play")
			for _, u in { 0, 0.5, 0.999 } do
				local g = RivalRules.gap(R, u)
				check(
					g >= R.schedule.every - R.schedule.jitter - 1
						and g <= R.schedule.every + R.schedule.jitter + 1,
					"gaps near 20 min"
				)
			end
			-- the other side's rivals, the unmet first, never the same twice in a row
			local saved = {}
			local seen = {}
			local last = nil
			for k = 1, 40 do
				local id = RivalRules.pick(R, "hero", saved, last, (k * 0.37) % 1) :: string
				check(id ~= nil and R.roster[id].side == "villain", "a hero meets villains")
				check(id ~= last, "never twice in a row")
				local s = RivalRules.get(saved, id)
				s.met += 1
				seen[id] = true
				last = id
			end
			local villains = 0
			for _, id in R.order do
				if R.roster[id].side == "villain" then
					villains += 1
					check(seen[id] == true, "every villain comes round: " .. id)
				end
			end
			check(RivalRules.pick(R, "villain", {}, nil, 0.2) ~= nil, "a villain meets heroes")
			-- escapes, then a win ranks it up, stronger next time
			local s = RivalRules.get({}, "Cinderjaw")
			s.met = 1
			check(RivalRules.escapes(R, s, R.escapeAt - 0.01), "it escapes in its first meetings")
			s.met = R.escapesUntil + 1
			check(not RivalRules.escapes(R, s, 0.05), "then it fights to the end")
			RivalRules.record(R, s, "win")
			check(s.rank == 2 and s.met == 0 and s.wins == 1, "a win ranks it up")
			check(RivalRules.hpMult(R, 2) > RivalRules.hpMult(R, 1), "stronger next time")
			check(RivalRules.tierLevel(R, 10, 3) > 10, "and sharper")
			local clean = RivalRules.clean(
				R,
				{ Cinderjaw = { rank = 99, met = -3, wins = "x" }, Nobody = { rank = 1 } }
			)
			check(
				clean.Cinderjaw.rank == R.maxRank and clean.Cinderjaw.met == 0 and clean.Nobody == nil,
				"the save is cleaned"
			)
		end
	)

	test("Duel: the server, the devices and the capture mode are wired", function()
		local function read(path: string): string
			local fs = require("@lune/fs")
			return fs.readFile(path)
		end
		local es = read("src/server/Services/EnemyService.luau")
		check(
			string.find(es, 'ev.k == "duel"', 1, true) ~= nil
				and string.find(es, 'ev.k == "smash"', 1, true) ~= nil,
			"DUEL and smash handled"
		)
		check(
			string.find(es, "DuelSim.wants(Config, e.cfg)", 1, true) ~= nil,
			"every enemy hero spawns on the duel brain"
		)
		check(
			string.find(read("src/server/Services/ImpactService.luau"), "EnemyService.smashHook =", 1, true)
				~= nil,
			"its smashes reach the buildings"
		)
		check(
			string.find(read("src/server/Services/NemesisService.luau"), "duelOn(e, id)", 1, true) ~= nil,
			"the nemesis fights on it"
		)
		local cc = read("src/client/Controllers/CombatClient.luau")
		check(
			string.find(cc, "kind == DUEL", 1, true) ~= nil
				and string.find(cc, "CombatFx.cast(row, style", 1, true) ~= nil,
			"devices draw its real powers"
		)
		check(
			string.find(read("src/client/Fx/GuardFx.luau"), "row[1] == 22", 1, true) ~= nil,
			"its guard shows"
		)
		local cap = read("src/client/Controllers/CaptureMode.luau")
		check(string.find(cap, "RunService:IsStudio()", 1, true) ~= nil, "capture mode is Studio only")
		check(#Config.Duel.capture.scenes >= 5, "staged scenes to record")
		for _, sc in Config.Duel.capture.scenes do
			check(
				Config.Rivals.roster[sc.a] ~= nil and (sc.you or Config.Rivals.roster[sc.b] ~= nil),
				sc.name .. " names real rivals"
			)
		end
	end)
end
