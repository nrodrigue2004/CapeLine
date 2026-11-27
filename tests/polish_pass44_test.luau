-- The forty-fourth polish pass (2026-11-27): the underwater areas re-checked as a player lives them, after the balance
-- passes since they were built (Config.Deep, DeepLayout, UnderwaterService, the sea robots in EnemySim, the Leviathan
-- Engine). No new feature, no save change (ProfileSchema untouched). #0 is a small pure sim on the real rules:
--   (a) moving: each mobility pick's swim against its land top, the ring and the Trench by swimming, and an honest
--       swimmer at full 3D speed with a speed buff through MoveCheck (pull-backs)
--   (b) the sea robots against the street robots at levels 15, 30 and 40 (pass 27's 30 s EnemySim walk on
--       Formulas.enemyDamage's line against balance_sim's typical hero: seconds to down it, seconds to beat one)
--   (c) the Diver against a melee hero: seconds within 9 studs of a hero standing in the water and of one swimming at it
--   (d) torpedoes: a hit's share of a typical hero's health, and the hits on a hero swimming across at each swim speed
--   (e) the Leviathan Engine: skills that reach its hull from past its `below`, and its big hits' share of health
--   (f) sunken caches: a whole round's pay at levels 1 to 40, before and after the cache level rule
--   (g) Earth's silt cloud under the water: how much of a fight robots lose the hero
--   (h) the open Deep's sea robots round a swimmer (the ambient spawner was off since M6)
-- The rest are focused checks on each fix. The list is notes/Polish Pass.md ("Forty-fourth pass"); the Studio checks are
-- notes/Tasks.md 4150-4199. Called from tests/run.luau:
--   require("./polish_pass44_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 44" runs just these (DEEP_REPORT=1 prints the tables).

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local EnemySim = require("../src/shared/EnemySim")
	local Formulas = require("../src/shared/Formulas")
	local Progress = require("../src/shared/Progress")
	local DeepLayout = require("../src/shared/DeepLayout")
	local MoveMath = require("../src/shared/MoveMath")
	local MoveCheck = require("../src/shared/MoveCheck")
	local BossSim = require("../src/shared/BossSim")
	local AbilityRules = require("../src/shared/AbilityRules")
	local Sim = require("./balance_sim")
	local REPORT = process.env.DEEP_REPORT == "1"
	local E = Config.Enemies
	local S = E.scale
	local D = Config.Deep
	local M = Config.Move
	local WY = Config.World.coast.waterY
	local HALF = Config.City.mapSize / 2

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
	local ENS = SV .. "EnemyService.luau"
	local BSS = SV .. "BossService.luau"
	local UWS = SV .. "UnderwaterService.luau"
	local PKS = SV .. "PerkService.luau"
	local CBS = SV .. "CombatService.luau"
	local MVC = "src/client/Controllers/MoveController.luau"
	local function say(...)
		if REPORT then
			print(...)
		end
	end

	-- a config with one robot's row replaced (the "before" rows)
	local function withEnemy(kind: string, row: any): any
		local enemies = table.clone(E)
		enemies[kind] = row
		return setmetatable({ Enemies = enemies }, { __index = Config })
	end
	local OLD_DIVER = table.clone(E.Diver)
	OLD_DIVER.orbit = { min = 16, max = 28 }
	OLD_DIVER.fair = nil
	OLD_DIVER.fleeBelow = 0.2
	local OLD_REACT = table.clone(D.reactions)
	OLD_REACT.earthEvery = nil

	-- a flat sea 40 deep (the sea robots' world) or dry street
	local FLOOR = -40
	local function seaWorld(config: any, wet: boolean): any
		local seed = 44
		return EnemySim.new(config, {
			heightAt = function(): number
				return if wet then FLOOR else 0
			end,
			water = function(_x: number, y: number): boolean
				return wet and y < WY - 0.5 and y >= FLOOR - 2
			end,
			random = function(): number
				seed = (seed * 1103515245 + 12345) % 2147483648
				return seed / 2147483648
			end,
		})
	end
	-- the real Deep (DeepLayout's areas and floors)
	local function deepWorld(): any
		local seed = 7
		return EnemySim.new(Config, {
			heightAt = function(x: number, z: number, y: number?): number
				if y and y < WY - 0.5 then
					local f = DeepLayout.floorAt(Config, x, z, y)
					if f then
						return f
					end
				end
				return if DeepLayout.area(Config, x, z) then WY else 0
			end,
			water = function(x: number, y: number, z: number): boolean
				return DeepLayout.underwater(Config, x, y, z)
			end,
			random = function(): number
				seed = (seed * 1103515245 + 12345) % 2147483648
				return seed / 2147483648
			end,
		})
	end

	---------------------------------------------------------------------------
	-- (b) a robot's damage a second on a hero 30 studs off at level 20 (pass 27 and 42's walk)
	---------------------------------------------------------------------------
	local STREET = { "BurglarBot", "BruteBot", "SparkDrone", "SneakBot" }
	local SEA = { "Diver", "Anchor", "TorpedoSentry" }
	local dpsCache: { [string]: number } = {}
	local function dps20(kind: string): number
		if dpsCache[kind] then
			return dpsCache[kind]
		end
		local cfg = E[kind]
		local wet = cfg.sea == true
		local sim = seaWorld(Config, wet)
		-- a swimmer at mid depth; the Anchor walks the seabed, so its hero is down there with it
		local base = if wet then (if kind == "Anchor" then FLOOR + 3 else -20) else 3
		EnemySim.spawn(sim, kind, 0, if cfg.ai == "flyer" then base + 10 else base, 0, 20)
		local h = { id = 1, x = 0, y = base, z = -30, alive = true, lx = 0, lz = 1 }
		local total, t = 0, 0
		while t < 30 do
			t += 0.1
			EnemySim.step(sim, t, { h })
			for _, ev in EnemySim.drainEvents(sim) do
				if ev.k == "hit" and ev.hero == 1 then
					total += ev.damage
				end
			end
		end
		dpsCache[kind] = total / 30
		return dpsCache[kind]
	end
	local function downIn(kind: string, level: number): number
		local _, hp = Sim.typical(Config, level)
		local d = dps20(kind) * (S.dmgBase + S.dmgPerLevel * level) / (S.dmgBase + S.dmgPerLevel * 20)
		return hp / d
	end
	local function beatIn(kind: string, level: number): number
		local dps = Sim.typical(Config, level)
		return Formulas.enemyHealth(Config, kind, level) / (1 - (E[kind].mitigation or 0)) / dps
	end

	---------------------------------------------------------------------------
	-- (c) the Diver against a melee hero
	---------------------------------------------------------------------------
	-- seconds of 30 the Diver is within 9 studs of a hero standing in the water (chase = 0) or swimming at it
	-- (chase studs a second, stopping 3 studs off), each of the hero's hits landing as a hit on it while in reach
	local function diverClose(config: any, chase: number): number
		local sim = seaWorld(config, true)
		local e = EnemySim.spawn(sim, "Diver", 30, -20, 0, 20) :: any
		local h = { id = 1, x = 0, y = -20, z = 0, alive = true, lx = 1, lz = 0 }
		local close, t, hitAt = 0, 0, 0
		while t < 30 do
			t += 0.05
			EnemySim.step(sim, t, { h })
			EnemySim.drainEvents(sim)
			local dx, dy, dz = e.x - h.x, e.y - h.y, e.z - h.z
			local d = math.sqrt(dx * dx + dy * dy + dz * dz)
			if chase > 0 and d > 3 then
				local step = math.min(chase * 0.05, d - 3)
				h.x += dx / d * step
				h.y = math.clamp(h.y + dy / d * step, FLOOR + 2, WY - 2)
				h.z += dz / d * step
			end
			if d <= 9 then
				close += 0.05
				if t - hitAt >= 1 and e.alive then
					-- a melee swing a second; small, so the robot lives the whole run
					hitAt = t
					EnemySim.damage(sim, e.id, 1, 1, h.x, h.z)
					e.health = e.maxHealth
				end
			end
		end
		return close
	end

	---------------------------------------------------------------------------
	-- (d) torpedoes: hits on a hero swimming across a Torpedo Sentry's aim, 50 studs off, for 30 s
	---------------------------------------------------------------------------
	local function torpedoes(swim: number): (number, number)
		local sim = seaWorld(Config, true)
		EnemySim.spawn(sim, "TorpedoSentry", 0, FLOOR, 0, 20)
		local h = { id = 1, x = -60, y = -20, z = 50, alive = true, lx = 1, lz = 0 }
		local fired, hits, t, dir = 0, 0, 0, 1
		while t < 30 do
			t += 0.05
			h.x += dir * swim * 0.05
			if math.abs(h.x) > 70 then
				dir = -dir -- back and forth across its front
			end
			EnemySim.step(sim, t, { h })
			for _, ev in EnemySim.drainEvents(sim) do
				if ev.k == "shot" then
					fired += 1
				elseif ev.k == "hit" and ev.hero == 1 then
					hits += 1
				end
			end
		end
		return fired, hits
	end

	---------------------------------------------------------------------------
	-- (e) the Leviathan Engine: damaging skills (with a range) that reach its hull's skin from just past `below`
	---------------------------------------------------------------------------
	local LEV = Config.Boss.bosses.LeviathanEngine
	local function hullGap(): number
		for _, t in LEV.targets do
			if t.id == "hull" then
				return (LEV.below + 1) + t.at[2] - t.r
			end
		end
		return math.huge
	end
	local function reachingSkills(): (number, number, number)
		local gap = hullGap()
		local total, reach, paths = 0, 0, 0
		for _, set in Config.Abilities.sets do
			local any = false
			for _, r in Sim.rows(Config, set) do
				if r.range and r.coeff and r.coeff > 0 then
					total += 1
					if r.range >= gap then
						reach += 1
						any = true
					end
				end
			end
			if any then
				paths += 1
			end
		end
		return reach, total, paths
	end

	---------------------------------------------------------------------------
	-- (f) a whole round of the ten caches (7 on the shelf, 3 in the Trench's depths) for a hero of `level`
	---------------------------------------------------------------------------
	local LAYOUT = DeepLayout.build(Config)
	local function cacheRound(level: number, capped: boolean): (number, number)
		local cr, rr = 0, 0
		for _, c in LAYOUT.caches do
			local zone = DeepLayout.zoneLevel(Config, c.x, c.y, c.z, level)
			local paid = if capped then DeepLayout.cacheLevel(Config, zone, level) else zone
			local a, b = Progress.earn(Config, "deepCache", paid)
			cr += a
			rr += b
		end
		return cr, rr
	end

	---------------------------------------------------------------------------
	-- (g) Earth's silt: the share of 120 s robots lose an Earth hero casting each skill of its quickest legal loadout on
	-- cooldown under the water (reactions: the rule's numbers)
	---------------------------------------------------------------------------
	local function siltUptime(level: number, reactions: any): number
		local config = setmetatable({ Deep = setmetatable({ reactions = reactions }, { __index = D }) }, {
			__index = Config,
		})
		local hero = Sim.hero(Config, "Earth", level)
		local best = 0
		for _, lo in Sim.loadouts(Config, hero) do
			local nextAt: { [number]: number } = {}
			local hiddenUntil, siltAt = 0, nil
			local hidden, t, dt = 0, 0, 0.05
			while t < 120 do
				for i, r in lo do
					if (nextAt[i] or 0) <= t then
						nextAt[i] = t
							+ AbilityRules.cooldown(
								Config,
								Formulas,
								r,
								{ classId = hero.classId, focus = hero.focus }
							)
						if DeepLayout.siltReady(config, siltAt, t) then
							siltAt = t
							hiddenUntil = t + reactions.earthHide
						end
					end
				end
				if hiddenUntil > t then
					hidden += dt
				end
				t += dt
			end
			best = math.max(best, hidden / 120)
		end
		return best
	end

	---------------------------------------------------------------------------
	-- (h) the open Deep's sea robots round a swimmer for 60 s (the server's 10 Hz populate, EnemyService's opts)
	---------------------------------------------------------------------------
	local function seaOpts(level: number): any
		return {
			near = D.ambient,
			level = function(_h: any, x: number, y: number, z: number): number
				return DeepLayout.zoneLevel(Config, x, y, z, level)
			end,
		}
	end
	local function ambientRun(x: number, y: number, z: number, level: number, arenas: any?): (any, { any })
		local sim = deepWorld()
		local h = { id = 1, x = x, y = y, z = z, alive = true, lx = 0, lz = 1 }
		for t = 0.1, 60, 0.1 do
			local list = {}
			if DeepLayout.ambientFor(Config, h.x, h.y, h.z, false, arenas) then
				list = { h }
			end
			EnemySim.populate(sim, list, t, nil, seaOpts(level))
			EnemySim.step(sim, t, { h })
			EnemySim.drainEvents(sim)
		end
		local out = {}
		for _, e in sim.enemies do
			if e.alive then
				table.insert(out, e)
			end
		end
		return sim, out
	end
	local SHELF = { x = 0, y = -12, z = HALF + 300 }
	local TRENCH = { x = 300, y = -200, z = 3500 }

	test(
		"Polish pass 44 #0: the Deep as a player lives it (moving, robots, torpedoes, the Leviathan, caches)",
		function()
			-- (a) moving
			say(
				"\n(a) swim against land (rank 0; the ring 600 studs, the Trench floor 240 under the surface):"
			)
			for _, pick in M.mobilityOrder do
				local m = M.mobility[pick]
				local land = MoveMath.speedCap(M, { [pick] = true }, false)
				local swim = MoveMath.swimSpeed(M, m.swim, {})
				local buffed = MoveMath.swimSpeed(M, m.swim, { speedBuff = 0.25 })
				local down = swim * M.omni.swimVertical
				say(
					string.format(
						"  %-8s land top %3.0f  swim %2.0f (%.0f%%)  +25%% buff %2.0f > %2.0f  ring %2.0f s  Trench dive %4.1f s",
						pick,
						land,
						swim,
						swim / land * 100,
						swim,
						buffed,
						D.ring.width / swim,
						(WY - D.trench.floor) / down
					)
				)
				check(swim >= M.swim.base and swim < land, pick .. ": swims slower than its land top")
			end
			-- (b) sea robots against street robots
			say("\n(b) one robot against a typical hero (seconds to down it / to beat one):")
			local rows = {}
			for _, kind in STREET do
				table.insert(rows, kind)
			end
			for _, kind in SEA do
				table.insert(rows, kind)
			end
			local medianStreet: { [number]: { number } } = {}
			for _, kind in rows do
				local line = string.format("  %-14s", kind)
				for _, L in { 15, 30, 40 } do
					local dn, bt = downIn(kind, L), beatIn(kind, L)
					line ..= string.format("  L%d %3.0f / %.2f s", L, dn, bt)
					if E[kind].sea then
						check(
							dn >= 30 and dn < 120,
							string.format("%s at %d downs a hero in %.0f s (30-120)", kind, L, dn)
						)
						check(bt <= 3, string.format("%s at %d is beaten in %.2f s (3 at most)", kind, L, bt))
					else
						medianStreet[L] = medianStreet[L] or {}
						table.insert(medianStreet[L], dn)
					end
				end
				say(line)
			end
			-- (c) the Diver
			local OLD = withEnemy("Diver", OLD_DIVER)
			local standBefore, standAfter = diverClose(OLD, 0), diverClose(Config, 0)
			local chaseBefore, chaseAfter = diverClose(OLD, 36), diverClose(Config, 36)
			say(
				string.format(
					"\n(c) the Diver within 9 studs, of 30 s: a hero standing in the water %.1f > %.1f s, swimming at it at 36 %.1f > %.1f s",
					standBefore,
					standAfter,
					chaseBefore,
					chaseAfter
				)
			)
			check(
				standAfter >= 5 and standAfter > standBefore,
				"the Diver comes into a standing hero's reach"
			)
			check(chaseAfter >= chaseBefore, "a hero swimming at it reaches it at least as often")
			-- (d) torpedoes
			say(
				"\n(d) a torpedo's share of a typical hero's health; hits on a swimmer crossing 50 studs off:"
			)
			for _, L in { 15, 30, 40 } do
				local _, hp = Sim.typical(Config, L)
				local share = (S.dmgBase + S.dmgPerLevel * L) * E.TorpedoSentry.fire.coeff / hp
				say(string.format("  L%d one torpedo %.1f%% of health", L, share * 100))
				check(
					share <= 0.12,
					string.format("a torpedo is %.1f%% of a typical hero's health at %d", share * 100, L)
				)
			end
			local still = { torpedoes(0) }
			say(string.format("  standing still: %d of %d hit", still[2], still[1]))
			for _, v in { 36, 45, 60 } do
				local fired, hits = torpedoes(v)
				say(string.format("  swimming across at %d: %d of %d hit", v, hits, fired))
				check(
					hits < fired,
					string.format("swimming across at %d dodges some torpedoes (%d of %d)", v, hits, fired)
				)
			end
			-- (e) the Leviathan
			local reach, total, paths = reachingSkills()
			say(
				string.format(
					"\n(e) the Leviathan: %d of %d damaging skills (%d of 28 paths) reach its hull from %d under (out of its reach): before they hurt it, now nothing",
					reach,
					total,
					paths,
					LEV.below + 1
				)
			)
			for _, L in { 15, 30, 40 } do
				local _, hp = Sim.typical(Config, L)
				local big = (Config.Boss.scale.dmgBase + Config.Boss.scale.dmgPerLevel * L) * 2.0 / hp
				say(
					string.format(
						"  L%d Surge or Whirlpool (coeff 2.0) %.0f%% of a typical hero's health",
						L,
						big * 100
					)
				)
				check(big > 0.15 and big < 0.35, "a big hit is about a fifth of a hero's health (pass 33)")
			end
			-- (f) caches
			say(
				"\n(f) a whole round of the ten caches (Credits, Renown) before > after; one incident at the hero's level:"
			)
			for _, L in { 1, 5, 15, 30, 40 } do
				local c0, r0 = cacheRound(L, false)
				local c1, r1 = cacheRound(L, true)
				local ic, ir = Progress.earn(Config, "incident", L)
				say(
					string.format(
						"  L%d %d Cr %d R > %d Cr %d R  (incident %d Cr %d R)",
						L,
						c0,
						r0,
						c1,
						r1,
						ic,
						ir
					)
				)
				if L >= 30 then
					check(c0 == c1 and r0 == r1, "a hero near the Trench's floor is paid as before at " .. L)
				end
			end
			-- (g) Earth's silt
			say("\n(g) robots lose an Earth hero under the water, share of a fight (before > after):")
			for _, L in { 15, 30, 40 } do
				local before, after = siltUptime(L, OLD_REACT), siltUptime(L, D.reactions)
				say(string.format("  L%d %.0f%% > %.0f%%", L, before * 100, after * 100))
				check(
					before > 0.5 and after <= 0.3,
					string.format("silt uptime %.2f > %.2f at %d", before, after, L)
				)
			end
			-- (h) the open Deep's robots
			local _, shelf = ambientRun(SHELF.x, SHELF.y, SHELF.z, 5)
			local _, trench = ambientRun(TRENCH.x, TRENCH.y, TRENCH.z, 20)
			say(
				string.format(
					"\n(h) sea robots round a swimmer after 60 s: before 0 anywhere (the spawner was off); the shelf %d (level %d), the Trench's depths %d (level %d)",
					#shelf,
					if shelf[1] then shelf[1].level else 0,
					#trench,
					if trench[1] then trench[1].level else 0
				)
			)
			check(#shelf >= 2 and #trench >= 2, "sea robots keep a swimmer company")
		end
	)

	test(
		"Polish pass 44 #1: the open Deep has sea robots, at the area's level, never in a boss's arena",
		function()
			local A = D.ambient
			check(
				A ~= nil and A.on == true and A.count >= 1 and A.radius > A.minDistance,
				"Config.Deep.ambient is on"
			)
			check(
				E.nearHero ~= nil and not has(ENS, "EnemyService.populate = true"),
				"the land's spawner stays off"
			)
			-- the rule
			check(
				DeepLayout.ambientFor(Config, SHELF.x, SHELF.y, SHELF.z, false, nil),
				"a swimmer on the shelf"
			)
			check(
				not DeepLayout.ambientFor(Config, SHELF.x, 10, SHELF.z, false, nil),
				"not a hero over the water"
			)
			check(not DeepLayout.ambientFor(Config, 0, 3, 0, false, nil), "not a hero on land")
			check(
				not DeepLayout.ambientFor(Config, SHELF.x, SHELF.y, SHELF.z, true, nil),
				"not in a scene or private run"
			)
			local a = D.trench.arena
			local arenas = { { x = a.x, z = a.z, r = LEV.arenaRadius } }
			check(
				not DeepLayout.ambientFor(Config, a.x + 50, -30, a.z, false, arenas),
				"not in a live world boss's arena"
			)
			check(DeepLayout.ambientFor(Config, a.x + 50, -30, a.z, false, {}), "the Trench with no fight on")
			-- the spawner: sea robots at the area's zone level
			local sim, shelf = ambientRun(SHELF.x, SHELF.y, SHELF.z, 5)
			for _, e in shelf do
				check(e.cfg.sea == true, "only sea robots (" .. e.kind .. ")")
				check(e.ambient == true, "marked as the Deep's own")
				check(e.level == D.zoneFloor.shelf, "at the shelf's level " .. e.level)
				check(DeepLayout.underwater(Config, e.x, e.y, e.z), e.kind .. " in the water")
			end
			check(#shelf <= A.count + 1, "at most the count near (" .. #shelf .. ")")
			local _, trench = ambientRun(TRENCH.x, TRENCH.y, TRENCH.z, 40)
			for _, e in trench do
				check(e.level == 40, "a level 40 meets its own level in the Trench (" .. e.level .. ")")
			end
			local _, boss = ambientRun(a.x + 50, -30, a.z, 20, arenas)
			check(#boss == 0, "none round a hero at a live boss's arena (" .. #boss .. ")")
			-- the sweep: only the Deep's own robots go once nobody is near; another service's untagged robot stays
			local other = EnemySim.spawn(sim, "Diver", SHELF.x + 20, -10, SHELF.z, 5) :: any
			for t = 61, 200, 1 do
				EnemySim.populate(sim, {}, t, nil, seaOpts(5))
				EnemySim.step(sim, t, {})
			end
			local left = 0
			for _, e in sim.enemies do
				if e.ambient then
					left += 1
				end
			end
			check(left == 0, "the Deep's robots go 30 s after the last swimmer (" .. left .. " left)")
			check(sim.byId[other.id] ~= nil, "an untagged robot another service made stays")
			-- the server wires it
			check(
				has(ENS, "DeepLayout.ambientFor(Config, h.x, h.y, h.z, away, arenas)"),
				"EnemyService runs the rule"
			)
			check(
				has(ENS, "EnemySim.populate(sim, seaList, os.clock(), nil, seaOpts)"),
				"EnemyService populates the Deep"
			)
			check(has(BSS, "EnemyService.bossArenas = function()"), "BossService names the live arena")
			check(
				has(ENS, "keyOf[e.id] = nil -- an open-world robot"),
				"a new sea robot carries no old solo key"
			)
			local told = 0
			local s2 = deepWorld()
			local h = { id = 1, x = SHELF.x, y = SHELF.y, z = SHELF.z, alive = true, lx = 0, lz = 1 }
			local o = seaOpts(5)
			o.spawned = function()
				told += 1
			end
			for t = 0.1, 20, 0.1 do
				EnemySim.populate(s2, { h }, t, nil, o)
			end
			check(told == #s2.enemies and told > 0, "spawned is told of each one (" .. told .. ")")
		end
	)

	test("Polish pass 44 #2: the Diver is fair to melee (the Crane Trooper's rules)", function()
		local cfg = E.Diver
		check(cfg.fair ~= nil and cfg.fleeBelow == 0, "fair, never flees")
		check(cfg.orbit.max <= E.SparkDrone.orbit.max, "orbits as close as the Crane Trooper")
		-- a hit stalls it where it is (a land flyer sinks to the ground)
		local sim = seaWorld(Config, true)
		local h = { id = 1, x = 0, y = -20, z = 0, alive = true, lx = 1, lz = 0 }
		local e = EnemySim.spawn(sim, "Diver", 12, -18, 0, 10) :: any
		for i = 1, 20 do
			EnemySim.step(sim, i / 20, { h })
		end
		local y0 = e.y
		EnemySim.damage(sim, e.id, 5, 1, h.x, h.z)
		for i = 21, 36 do
			EnemySim.step(sim, i / 20, { h })
		end
		check(math.abs(e.y - y0) <= 1.5, string.format("stalls in the water (y %.1f > %.1f)", y0, e.y))
		check(e.y > FLOOR + 6, "not sunk to the seabed")
		local land = seaWorld(Config, false)
		local tr = EnemySim.spawn(land, "SparkDrone", 15, 14, 0, 10) :: any
		local lh = { id = 1, x = 0, y = 3, z = 0, alive = true }
		for i = 1, 20 do
			EnemySim.step(land, i / 20, { lh })
		end
		EnemySim.damage(land, tr.id, 5, 1, lh.x, lh.z)
		for i = 21, 36 do
			EnemySim.step(land, i / 20, { lh })
		end
		check(tr.y <= 4, "the Crane Trooper still staggers down to the street")
		check(diverClose(Config, 0) >= 5, "within a standing hero's reach 5 s or more of 30")
	end)

	test(
		"Polish pass 44 #3: swimming takes the class bonus and speed buffs; honest swimmers are never pulled back",
		function()
			local base = MoveMath.swimSpeed(M, M.mobility.flight.swim, {})
			check(base == M.mobility.flight.swim, "a plain swim is the pick's")
			local function near(a: number, b: number): boolean
				return math.abs(a - b) < 1e-6
			end
			check(near(MoveMath.swimSpeed(M, 50, { speedBuff = 0.25 }), 62.5), "+25% speed: 62.5")
			check(near(MoveMath.swimSpeed(M, 50, { classSpeed = 0.1 }), 55), "the class's +10%")
			check(
				near(MoveMath.swimSpeed(M, 50, { swimBuff = 0.5, slow = 0.5 }), 37.5),
				"the Coilfin and a slow"
			)
			check(MoveMath.swimSpeed(M, nil, {}) == M.swim.base, "no pick: the base swim")
			check(has(MVC, "MoveMath.swimSpeed(M, mob().swim, {"), "MoveController swims through it")
			-- every pick at full 3D speed (the stick along the camera's pitch: swimVertical up), buffed, through MoveCheck at
			-- 10 Hz with jittered samples: no pull-back
			local pulls = 0
			for _, pick in M.mobilityOrder do
				for _, o in { {}, { speedBuff = 0.25, classSpeed = 0.1 }, { swimBuff = 0.6 } } do
					local v = MoveMath.swimSpeed(M, M.mobility[pick].swim, o)
					local up = v * M.omni.swimVertical
					local cap = MoveMath.guardCap(M, { [pick] = true }, false, {
						speedBuff = o.speedBuff,
						classSpeed = o.classSpeed,
					}) * (1 + (o.swimBuff or 0))
					local st = MoveCheck.new(0, -200, 0, 0)
					local x, y, t = 0, -200, 0
					for i = 1, 300 do
						local dt = if i % 7 == 0 then 0.18 elseif i % 7 == 1 then 0.02 else 0.1
						t += dt
						x += v * dt
						y = math.min(y + up * dt, -5)
						local ok, _, wait = MoveCheck.sample(st, x, y, 0, t, cap, M, Config.Safety)
						if not ok and not wait then
							pulls += 1
						end
					end
				end
			end
			check(pulls == 0, "honest swimmers pulled back " .. pulls .. " times")
		end
	)

	test("Polish pass 44 #4: the Leviathan Engine cannot be hurt from past its reach", function()
		local reach = reachingSkills()
		check(reach > 0, "skills do reach its hull from past `below` (" .. reach .. "), so the gate matters")
		local sim = { cfg = LEV, y = WY } :: any
		check(
			BossSim.outOfReach(sim, { id = 1, x = 0, y = WY - LEV.below - 1, z = 0, alive = true }),
			"61 under: out"
		)
		check(
			not BossSim.outOfReach(sim, { id = 1, x = 0, y = WY - 20, z = 0, alive = true }),
			"20 under: in"
		)
		check(
			has(BSS, "{ id = by.id, x = at.X, y = at.Y, z = at.Z, alive = true }")
				and has(BSS, "BossSim.outOfReach(")
				and has(BSS, "return 0, false"),
			"its targets take nothing from a hero out of its reach"
		)
		check(
			has(BSS, "if heroId and sim.cfg.below then"),
			"only a boss with `below` (the War-Frame and the rest as before)"
		)
	end)

	test("Polish pass 44 #5: the water breaks a fall for Quakeheel; Echo Trail trails a fast swim", function()
		check(
			has(PKS, "local wet = DeepLayout.underwater(Config, pos.X, pos.Y, pos.Z)"),
			"PerkService reads the water"
		)
		check(
			has(PKS, "t.airborne, t.peak = false, pos.Y"),
			"a swim resets the fall's peak (no seabed quake)"
		)
		local i = string.find(src(PKS), "if wet then", 1, true) or 0
		local j = string.find(src(PKS), "elseif inAir then", 1, true) or 0
		check(i > 0 and j > i, "under the water comes before the air")
		local block = string.sub(src(PKS), i, j)
		check(string.find(block, "EchoTrail", 1, true) ~= nil, "Echo Trail under the water")
		check(string.find(block, "Quakeheel", 1, true) == nil, "no Quakeheel under the water")
		check(DeepLayout.underwater(Config, SHELF.x, SHELF.y, SHELF.z), "a shelf swimmer is under the water")
	end)

	test("Polish pass 44 #6: Earth's silt cloud at most once every earthEvery seconds", function()
		local R = D.reactions
		check(R.earthEvery ~= nil and R.earthEvery > R.earthHide, "earthEvery outlasts the cloud")
		check(DeepLayout.siltReady(Config, nil, 0), "the first is ready")
		check(not DeepLayout.siltReady(Config, 10, 10 + R.earthEvery - 0.1), "not again before earthEvery")
		check(DeepLayout.siltReady(Config, 10, 10 + R.earthEvery), "ready after")
		check(has(CBS, "if DeepLayout.siltReady(Config, hero.siltAt, now) then"), "CombatService gates it")
		check(siltUptime(30, R) <= R.earthHide / R.earthEvery + 0.02, "uptime at most earthHide / earthEvery")
	end)

	test("Polish pass 44 #7: a sunken cache pays at most caches.over levels over the hero", function()
		local over = D.caches.over
		check(over ~= nil and over >= 1, "caches.over is set")
		check(
			DeepLayout.cacheLevel(Config, 35, 1) == 1 + over,
			"a level 1 in the Trench's depths: " .. (1 + over)
		)
		check(DeepLayout.cacheLevel(Config, 35, 30) == 35, "a level 30 there: the zone's 35")
		check(
			DeepLayout.cacheLevel(Config, 40, 40) == 40,
			"a level 40 on the shelf: its own 40 (the zone is never under the hero)"
		)
		local c1 = cacheRound(1, true)
		local c0 = cacheRound(1, false)
		check(c1 < c0 * 0.75, string.format("a level 1's round %d < %d Credits", c1, c0))
		check(
			has(
				UWS,
				'EconomyService.reward(player, "deepCache", DeepLayout.cacheLevel(Config, level, hero.level))'
			),
			"UnderwaterService pays through it"
		)
		check(
			has(UWS, 'GearService.grant(player, "deepCache", level)'),
			"the gear roll keeps the zone's level"
		)
	end)

	test("Polish pass 44 #8: Magnet Palm's doubled rescue reach holds for a Sunken Line commuter", function()
		local GearMath = require("../src/shared/GearMath")
		local plain = GearMath.rescueReach(Config, {}, D.rescues.reach, 0)
		local palm = GearMath.rescueReach(Config, { MagnetPalm = true }, D.rescues.reach, 0)
		check(
			plain == D.rescues.reach and palm == D.rescues.reach * Config.Gear.perks.MagnetPalm.range,
			"8 > 16"
		)
		check(
			has(UWS, "local reach = GearMath.rescueReach(Config, hero.perks, D.rescues.reach, 0)")
				and has(UWS, "dist(pos, r.x, r.y, r.z) <= reach"),
			"UnderwaterService picks a commuter up at the perk's reach"
		)
	end)
end
