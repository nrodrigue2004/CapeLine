-- The thirty-second polish pass (2026-11-26): performance after passes 7 to 30, for a 30-player server and for phones.
-- Same outputs, cheaper: every fix here is checked to give the same answers as before (the old code's sums, kept in
-- the test where the old code was pure) and, where Lune can time it, against a budget with a wide margin (machines
-- and a shared CPU differ). PASS32_REPORT=1 prints the timings. The list and the before/after table are
-- notes/Polish Pass.md ("Thirty-second pass"); the Studio checks (MicroProfiler, phone frame rate) are notes/Tasks.md
-- 3050-3099. Called from tests/run.luau:
--   require("./polish_pass32_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 32" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local EnemySim = require("../src/shared/EnemySim")
	local SlabRules = require("../src/shared/SlabRules")
	local PvpRules = require("../src/shared/PvpRules")
	local AbilityRules = require("../src/shared/AbilityRules")
	local Rng = require("../src/shared/Rng")
	local REPORT = process.env.PASS32_REPORT == "1"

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
	local CL = "src/client/"
	local function report(fmt: string, ...: any)
		if REPORT then
			print(string.format("\nPass 32: " .. fmt, ...))
		end
	end
	-- the best of `n` timed runs of fn (a shared CPU makes single runs noisy), in ms
	local function best(n: number, fn: () -> ()): number
		local b = math.huge
		for _ = 1, n do
			local t0 = os.clock()
			fn()
			b = math.min(b, (os.clock() - t0) * 1000)
		end
		return b
	end

	---------------------------------------------------------------------------
	-- #1 the robots' heights in real holes
	---------------------------------------------------------------------------

	local S = Config.Destruction.ground.slab
	local G = Config.Destruction.ground
	-- a crater book's list as the server keeps it: slab holes (some in a private run's phase) among terrain craters
	local function holes(seed: number, n: number): ({ any }, { [number]: number })
		local rng = Rng.new(seed)
		local list, filled = {}, {}
		for i = 1, n do
			local slab = i % 3 ~= 0
			table.insert(list, {
				id = i,
				x = (Rng.next(rng) - 0.5) * 1200,
				y = Rng.next(rng) * 4,
				z = (Rng.next(rng) - 0.5) * 1200,
				r = 3 + Rng.next(rng) * 9,
				deep = Rng.int(rng, 1, 3),
				ground = if slab then "slab" else "terrain",
				phase = if i % 11 == 0 then 4 else nil,
			})
			if i % 4 == 0 then
				filled[i] = 0.5
			end
		end
		return list, filled
	end
	-- what CraterService.holeFloor did before the pass: robotFloor on every open-world slab hole
	local function oldFloor(list: { any }, filled: { [number]: number }, x: number, z: number): number?
		local bestF: number? = nil
		for _, c in list do
			if c.ground == "slab" and c.phase == nil then
				local f = SlabRules.robotFloor(S, G, c, x, z, filled[c.id])
				if f and (not bestF or f < bestF) then
					bestF = f
				end
			end
		end
		return bestF
	end

	test(
		"Polish pass 32 #1: a robot's height in the holes is the same floor, without a call a hole",
		function()
			local list, filled = holes(5, 64)
			local rng = Rng.new(9)
			local n, inside, wrong = 0, 0, 0
			for _ = 1, 40000 do
				-- half the reads near a hole (inside, on the rim, just past it), half anywhere
				local x, z
				if Rng.next(rng) < 0.5 then
					local c = list[Rng.int(rng, 1, #list)]
					local h = SlabRules.half(S, c.r) * (0.5 + Rng.next(rng))
					x, z = c.x + (Rng.next(rng) * 2 - 1) * h, c.z + (Rng.next(rng) * 2 - 1) * h
				else
					x, z = (Rng.next(rng) - 0.5) * 1200, (Rng.next(rng) - 0.5) * 1200
				end
				local a, b = oldFloor(list, filled, x, z), SlabRules.floorAmong(S, G, list, filled, x, z)
				n += 1
				if a then
					inside += 1
				end
				if a ~= b then
					wrong += 1
				end
			end
			-- exactly on a square's edge too
			for _, c in list do
				local h = SlabRules.half(S, c.r)
				for _, p in { { c.x + h, c.z }, { c.x - h, c.z + h }, { c.x, c.z - h } } do
					n += 1
					if
						oldFloor(list, filled, p[1], p[2])
						~= SlabRules.floorAmong(S, G, list, filled, p[1], p[2])
					then
						wrong += 1
					end
				end
			end
			check(
				inside > 5000 and wrong == 0,
				string.format("%d reads (%d in a hole), %d differ", n, inside, wrong)
			)
			-- 64 craters (Destruction.ground.maxLive), 20,000 reads: the robots' heights in a busy minute's frames
			local reads = {}
			for i = 1, 20000 do
				reads[i] = { (Rng.next(rng) - 0.5) * 1200, (Rng.next(rng) - 0.5) * 1200 }
			end
			local before = best(5, function()
				for _, p in reads do
					oldFloor(list, filled, p[1], p[2])
				end
			end)
			local after = best(5, function()
				for _, p in reads do
					SlabRules.floorAmong(S, G, list, filled, p[1], p[2])
				end
			end)
			report("20,000 hole floor reads over 64 craters: %.2f ms before, %.2f ms after", before, after)
			check(after < before, string.format("cheaper (%.2f ms, was %.2f ms)", after, before))
			check(after < 60, string.format("%.2f ms for 20,000 reads (budget 60 ms)", after))
			check(
				has(SV .. "CraterService.luau", "return SlabRules.floorAmong(S, G, book.list, filled, x, z)"),
				"CraterService.holeFloor reads it"
			)
		end
	)

	test("Polish pass 32 #2: the city's heights find ParkBuilder once", function()
		check(has(SV .. "CityBuilder.luau", "local parkModule: any = nil"), "kept")
		check(
			not has(SV .. "CityBuilder.luau", "return require(script.Parent.ParkBuilder).heightAt(x, z)"),
			"no require a read"
		)
	end)

	---------------------------------------------------------------------------
	-- #3 a lower hero's PvP rank factor
	---------------------------------------------------------------------------

	-- what PvpRules.rankFactor did before the pass (two AbilityRules.effective rows every call)
	local function oldFactor(eff: any, level: number, other: number): number
		local row = eff and eff.id and Config.Abilities.list[eff.id]
		if not row or (row.slot ~= "skill" and row.slot ~= "super") then
			return 1
		end
		local L = PvpRules.levels(Config, level, other)
		if L <= PvpRules.level(Config, level) then
			return 1
		end
		local own = eff.rank or 1
		local lifted = PvpRules.liftRank(Config, row.slot, PvpRules.level(Config, other))
		if lifted <= own then
			return 1
		end
		local pick = eff.modPick or 1
		local a = AbilityRules.effective(Config, eff.id, own, pick)
		local b = AbilityRules.effective(Config, eff.id, lifted, pick)
		local ca, cb = tonumber(a.coeff) or 0, tonumber(b.coeff) or 0
		if ca <= 0 or cb <= 0 then
			return 1
		end
		return math.max(1, cb / ca)
	end

	test("Polish pass 32 #3: a lower hero's PvP hit has the same rank factor, its rows built once", function()
		local ids = {}
		for id, row in Config.Abilities.list do
			if row.slot == "skill" or row.slot == "super" then
				table.insert(ids, id)
			end
		end
		table.sort(ids)
		local n, wrong, lifted = 0, 0, 0
		for _, id in ids do
			for rank = 1, 5 do
				for pick = 1, 2 do
					local eff = AbilityRules.effective(Config, id, rank, pick)
					for _, pair in { { 5, 40 }, { 10, 40 }, { 20, 30 }, { 40, 10 }, { 15, 50 }, { 30, 31 } } do
						local a = oldFactor(eff, pair[1], pair[2])
						local b = PvpRules.rankFactor(Config, eff, pair[1], pair[2], AbilityRules.effective)
						n += 1
						if a > 1 then
							lifted += 1
						end
						if math.abs(a - b) > 1e-12 then
							wrong += 1
						end
					end
				end
			end
		end
		check(lifted > 100 and wrong == 0, string.format("%d hits (%d lifted), %d differ", n, lifted, wrong))
		-- after the first hit nothing is built: count the rows asked for
		local asked = 0
		local function counting(...)
			asked += 1
			return AbilityRules.effective(...)
		end
		local eff = AbilityRules.effective(Config, ids[1], 1, 1)
		PvpRules.rankFactor(Config, eff, 10, 40, counting)
		local first = asked
		for _ = 1, 100 do
			PvpRules.rankFactor(Config, eff, 10, 40, counting)
		end
		check(
			first <= 2 and asked == first,
			string.format("%d rows the first hit, %d more after", first, asked - first)
		)
		local effs = {}
		for i, id in ids do
			effs[i] = AbilityRules.effective(Config, id, 1, 1)
		end
		local before = best(5, function()
			for _ = 1, 20 do
				for _, e in effs do
					oldFactor(e, 10, 40)
				end
			end
		end)
		local after = best(5, function()
			for _ = 1, 20 do
				for _, e in effs do
					PvpRules.rankFactor(Config, e, 10, 40, AbilityRules.effective)
				end
			end
		end)
		report("%d lower-hero PvP hits: %.2f ms before, %.2f ms after", #effs * 20, before, after)
		check(after < before, string.format("cheaper (%.2f ms, was %.2f ms)", after, before))
	end)

	---------------------------------------------------------------------------
	-- #4 - #7 server and device paths only Roblox runs (Studio 3050-3099 time them)
	---------------------------------------------------------------------------

	test("Polish pass 32 #4: Power on a hit reads the hero's body only for a Shared Spark wearer", function()
		local s = src(SV .. "HeroService.luau")
		local i = string.find(s, "local function sharedMight", 1, true) or 0
		local j = string.find(s, "\nend\n", i, true) or #s
		local body = string.sub(s, i, j)
		local perk = string.find(body, "other.perks.SharedSpark", 1, true) or math.huge
		local pos = string.find(body, "pos = HeroService.position(hero)", 1, true) or 0
		check(pos > perk, "its own position after the first wearer is found")
	end)

	test("Polish pass 32 #5: the boss's crowd rows are kept and filled in place", function()
		check(
			has(
				SV .. "BossService.luau",
				"local crowdList: { { level: number, last: number?, near: boolean } } = {}"
			),
			"kept"
		)
		check(
			not has(SV .. "BossService.luau", "local rows = {}\n\tfor id, l in f.ledger do"),
			"no new rows a tick"
		)
	end)

	test("Polish pass 32 #6: the underwater client moves only commuters near the camera", function()
		check(type(Config.Deep.look.bobRange) == "number" and Config.Deep.look.bobRange >= 300, "bobRange")
		check(has(CL .. "Controllers/DeepClient.luau", "local bobRange = L.bobRange or math.huge"), "read")
		check(has(CL .. "Controllers/DeepClient.luau", "table.clear(carriedBy)"), "one carrier table")
		check(
			has(CL .. "Controllers/DeepClient.luau", "if (c :: any).left ~= left then"),
			"a cache's text once a second"
		)
	end)

	test("Polish pass 32 #7: building impacts share one ray params", function()
		check(has(CL .. "Fx/BuildingFx.luau", "local hitParams = RaycastParams.new()"), "kept")
		check(
			not has(
				CL .. "Fx/BuildingFx.luau",
				"local function rayParams(): RaycastParams\n\tlocal params = RaycastParams.new()"
			),
			"no new params an impact"
		)
	end)

	---------------------------------------------------------------------------
	-- #8 the robot tick (pass 6's crowd: Config's 90 robots and 30 heroes packed in one block)
	---------------------------------------------------------------------------

	-- 10 s of the crowd at 60 Hz: a checksum of every robot's place, health and target, the events, ms a step
	local function scene(seed: number, seconds: number): (number, number, number)
		local rng = Rng.new(seed)
		local sim = EnemySim.new(Config, {
			heightAt = function(x: number, z: number): number
				local gx, gz = (x + 1000) % 60, (z + 1000) % 60
				return if gx >= 20 and gz >= 20 then 30 else 0
			end,
			water = function()
				return false
			end,
			random = function()
				return Rng.next(rng)
			end,
		})
		local kinds = {}
		for _, k in Config.Enemies.order do
			local c = Config.Enemies[k]
			if not c.sea and not c.boss and not c.travel and not c.miniBoss then
				table.insert(kinds, k)
			end
		end
		local function spawnOne(kind: string)
			local x, z = Rng.int(rng, -2, 1) * 60 + Rng.next(rng) * 18 + 1, (Rng.next(rng) - 0.5) * 240
			EnemySim.spawn(sim, kind, x, if Config.Enemies[kind].ai == "flyer" then 30 else 0, z, 20)
		end
		local k = 0
		while #sim.enemies < Config.Enemies.caps.perServer do
			k += 1
			spawnOne(kinds[(k - 1) % #kinds + 1])
		end
		local heroes = {}
		for i = 1, 30 do
			local x, z = Rng.int(rng, -2, 1) * 60 + Rng.next(rng) * 18 + 1, (Rng.next(rng) - 0.5) * 240
			table.insert(
				heroes,
				{ id = i, x = x, y = 3, z = z, cx = x, cz = z, alive = true, lx = 0, lz = -1 }
			)
		end
		local t, acc, time, steps, events = 0, 0, 0, 0, 0
		while t < seconds do
			t += 1 / 60
			for i, h in heroes do
				local a = t * 0.3 + i
				h.x, h.z = h.cx + math.cos(a) * 25, h.cz + math.sin(a) * 25
			end
			local t0 = os.clock()
			EnemySim.step(sim, t, heroes)
			time += os.clock() - t0
			steps += 1
			acc += 1 / 60
			if acc >= 0.1 then
				acc -= 0.1
				for _ = 1, 8 do
					local e = sim.enemies[Rng.int(rng, 1, #sim.enemies)]
					if e then
						local h = heroes[Rng.int(rng, 1, #heroes)]
						EnemySim.damage(sim, e.id, e.maxHealth * 0.05, h.id, h.x, h.z)
					end
				end
				for _, ev in EnemySim.drainEvents(sim) do
					events += 1
					if ev.k == "die" then
						spawnOne(kinds[Rng.int(rng, 1, #kinds)])
					end
				end
			end
		end
		local sum = 0
		for _, e in sim.enemies do
			sum = (
				sum * 31
				+ math.floor(e.x * 1000)
				+ math.floor(e.y * 1000) * 7
				+ math.floor(e.z * 1000) * 13
				+ math.floor(e.health)
				+ (e.target or 0) * 17
			) % 2147483647
		end
		return sum, events, time / steps * 1000
	end

	test(
		"Polish pass 32 #8: the robot tick gives the same robots as before, inside pass 6's budget",
		function()
			-- the checksums the code before this pass gives for these scenes (taken from destroy-all 12403a72)
			-- (gaps126) retaken after the hero duels' squad brain (Shared.SquadSim: sidesteps, cover, led aim), which
			-- changes what robots do on purpose; the budget check below still holds the tick's cost
			local want = { [7] = { 406818233, 864 }, [11] = { 1025364533, 779 } }
			-- (2026-12-25, nate's Duet Overhaul Doc 3H) the rank and file have less health now (Config.Brawl.fodder): with
			-- that share taken off, a whole, standing robot must still do exactly what it did
			local fodder = Config.Brawl.fodder
			local share = fodder.hp
			fodder.hp = {}
			-- (2026-12-25) measured with the difficulty curve off (Config.Difficulty): with it on, robots attack sooner on
			-- purpose; tests/overhaul_boss_test.luau checks the curve itself
			local D = (T.Config or require("../src/config")).Difficulty
			local was = D.on
			D.on = false
			local worst = 0
			for seed, w in want do
				local sum, events, ms = scene(seed, 10)
				check(
					sum == w[1] and events == w[2],
					string.format("seed %d: %d, %d events", seed, sum, events)
				)
				worst = math.max(worst, ms)
			end
			fodder.hp = share
			D.on = was
			report("90 robots and 30 heroes: %.3f ms a 60 Hz step", worst)
			check(worst < 1.5, string.format("%.3f ms a step (pass 6's budget 1.5 ms)", worst))
			check(
				has("src/shared/EnemySim.luau", "if dx >= min or dx <= -min or dz >= min or dz <= -min then"),
				"far pairs skipped"
			)
		end
	)
end
