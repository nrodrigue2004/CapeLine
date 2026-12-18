-- The sixth polish pass (2026-11-23; nate: "lacks so much polish", "missions glitchy"): performance and smoothness in
-- the missions lane's systems. Hitches read as jank, so each fix here pins a budget: the server's robot tick with 30
-- heroes and a full city, the state packets each player is sent a second, the tables a phone makes a frame for the
-- robots and the effects, and the rows kept for heroes and players who are gone. The list is notes/Polish Pass.md
-- ("Sixth pass"). Called from tests/run.luau:
--   require("./polish_pass6_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 6" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local EnemySim = require("../src/shared/EnemySim")
	local EnemyBuffer = require("../src/shared/EnemyBuffer")
	local FxPlan = require("../src/shared/FxPlan")
	local SendGate = require("../src/shared/SendGate")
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
	-- the text of one function (from its line to the next top-level `end`)
	local function body(path: string, head: string): string
		local s = src(path)
		local i = string.find(s, head, 1, true)
		if not i then
			return ""
		end
		local j = string.find(s, "\nend\n", i, true) or #s
		return string.sub(s, i, j)
	end
	local SV = "src/server/Services/"
	local CL = "src/client/"

	-- A crowded city: Config's 90 robots (every street kind) and 30 heroes in a 240-stud square, the way a world boss
	-- or a busy block packs them; heroes circle, robots are hurt and replaced. heightAt counts its calls.
	local function crowd(seed: number)
		local calls = 0
		local function heightAt(x: number, z: number): number
			calls += 1
			local gx, gz = (x + 1000) % 60, (z + 1000) % 60
			return if gx >= 20 and gz >= 20 then 30 else 0
		end
		local rng = Rng.new(seed)
		local sim = EnemySim.new(Config, {
			heightAt = heightAt,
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
			table.insert(heroes, {
				id = i,
				x = x,
				y = 3,
				z = z,
				cx = x,
				cz = z,
				alive = true,
				lx = 0,
				lz = -1,
			})
		end
		local w = { sim = sim, heroes = heroes, t = 0, steps = 0, time = 0 }
		function w.run(seconds: number, each: ((number) -> ())?)
			local acc = 0
			local stop = w.t + seconds
			while w.t < stop do
				w.t += 1 / 60
				for i, h in heroes do
					local a = w.t * 0.3 + i
					h.x, h.z = h.cx + math.cos(a) * 25, h.cz + math.sin(a) * 25
				end
				local t0 = os.clock()
				EnemySim.step(sim, w.t, heroes)
				w.time += os.clock() - t0
				w.steps += 1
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
						if ev.k == "die" then
							spawnOne(kinds[Rng.int(rng, 1, #kinds)])
						end
					end
					if each then
						each(w.t)
					end
				end
			end
		end
		function w.calls(): number
			return calls
		end
		return w
	end

	---------------------------------------------------------------------------
	-- Server tick
	---------------------------------------------------------------------------

	test("Polish pass 6 #1: one count of every hero's robots gives each pick the same numbers", function()
		local w = crowd(11)
		local checked, wrong = 0, 0
		w.run(4, function()
			for _, e in w.sim.enemies do
				local tally = EnemySim.attackTally(w.sim, e)
				for _, h in w.heroes do
					checked += 1
					if (tally[h.id] or 0) ~= EnemySim.attackersOf(w.sim, h.id, e) then
						wrong += 1
					end
				end
			end
		end)
		check(checked > 50000 and wrong == 0, string.format("%d counts, %d differ", checked, wrong))
	end)

	test(
		"Polish pass 6 #1 #2: the robot tick's budget with 90 robots and 30 heroes packed in one block",
		function()
			local w = crowd(7)
			w.run(1) -- warm
			local c0, s0, t0 = w.calls(), w.steps, w.time
			w.run(8)
			local steps = w.steps - s0
			local perStep = (w.calls() - c0) / steps
			local ms = (w.time - t0) / steps * 1000
			-- before the pass: 108.8 ground reads a step on this scene; after: 102.0 (each hunter read the ground under
			-- every hero again, each think)
			check(perStep <= 104, string.format("%.1f ground reads a step (budget 104, was 108.8)", perStep))
			-- the budget is wide (machines differ); the server's whole frame is 16.7 ms
			check(ms < 1.5, string.format("%.3f ms a step at 60 Hz (budget 1.5 ms)", ms))
		end
	)

	test(
		"Polish pass 6 #1: a wave of 90 robots landing round 30 heroes picks its targets inside the budget",
		function()
			-- every new robot's first pick looks at all 30 heroes in reach: before the pass each look counted the robots on
			-- that hero again (0.23 ms a step over the wave's first second on the build machine; after: 0.155 ms)
			local total, n = 0, 0
			for _ = 1, 10 do
				local sim = EnemySim.new(Config, {
					heightAt = function()
						return 0
					end,
					water = function()
						return false
					end,
				})
				local heroes = {}
				for i = 1, 30 do
					table.insert(
						heroes,
						{ id = i, x = (i % 6) * 8, y = 3, z = (i // 6) * 8, alive = true, lx = 0, lz = -1 }
					)
				end
				for i = 1, 90 do
					EnemySim.spawn(sim, "BruteBot", (i % 10) * 6 - 10, 0, (i // 10) * 6 - 10, 5)
				end
				local t = 0
				for _ = 1, 60 do
					t += 1 / 60
					local t0 = os.clock()
					EnemySim.step(sim, t, heroes)
					total += os.clock() - t0
					n += 1
					EnemySim.drainEvents(sim)
				end
			end
			local ms = total / n * 1000
			check(ms < 1, string.format("%.3f ms a step (budget 1 ms)", ms))
		end
	)

	test(
		"Polish pass 6 #3: a hero who leaves takes their boss threat and suspicion rows with them",
		function()
			local sim = EnemySim.new(Config, {
				heightAt = function()
					return 0
				end,
			})
			local e = EnemySim.spawn(sim, "BruteBot", 0, 0, 0, 5) :: any
			EnemySim.addThreat(Config, e, 77, 500, 1)
			EnemySim.addThreat(Config, e, 78, 100, 1)
			e.susHero = 77
			EnemySim.forgetHero(sim, 77)
			check(e.threat[77] == nil and e.threat[78] ~= nil, "77's threat row gone, 78's kept")
			check(e.susHero == nil, "suspicion of 77 gone")
		end
	)

	test("Polish pass 6 #4: decoys' and minions' spawn rows are dropped 30 s after they go", function()
		local sim = EnemySim.new(Config, {
			heightAt = function()
				return 0
			end,
			random = function()
				return 0.5
			end,
		})
		for i = 1, 40 do
			EnemySim.populate(sim, { { id = -i, x = i * 500, y = 3, z = 0, alive = true } }, i * 0.1)
		end
		local rows = 0
		for _ in sim.heroMeta do
			rows += 1
		end
		check(rows == 40, string.format("%d decoy rows while they are out", rows))
		EnemySim.populate(sim, { { id = 1, x = 0, y = 3, z = 0, alive = true } }, 40)
		rows = 0
		for id in sim.heroMeta do
			rows += 1
			check(id == 1, "only the live hero's row is kept")
		end
		check(rows == 1, string.format("%d rows 30 s later (was 41 for good)", rows))
	end)

	---------------------------------------------------------------------------
	-- Network: state packets a second per player
	---------------------------------------------------------------------------

	test(
		"Polish pass 6 #10: a gate sends on a change or a keep-alive, never the same numbers again and again",
		function()
			local g = SendGate.new(5)
			local sent = 0
			-- an event over 120 s: its count moves every 8 s, its time left every second (left out of the key)
			for s = 0, 119 do
				local row = { 3, 120, -40, 120 - s, s // 8, 15, 1, 0, 0, 0, 0 }
				if SendGate.due(g, "all", SendGate.listKey({ row }, 4), s) then
					sent += 1
				end
			end
			-- before: 120 (one a second); the count moved 14 times
			check(sent <= 30 and sent >= 15, string.format("%d EventState packets in 120 s (was 120)", sent))
			-- a change always goes at once, even right after a send
			check(
				SendGate.due(g, "all", "x", 120.1) and not SendGate.due(g, "all", "x", 120.2),
				"a change goes at once"
			)
			check(SendGate.due(g, "all", "x", 125.2), "the keep-alive goes after 5 s")
			SendGate.forget(g, "all")
			check(SendGate.due(g, "all", "x", 125.3), "forgotten: the next goes")
			check(
				SendGate.rowKey({ 1, 2, 3 }, 2) == "1,3" and SendGate.rowKey({ 1, true, "a" }) == "1,true,a",
				"row keys"
			)
		end
	)

	test(
		"Polish pass 6 #10 #11 #12 #13 #20: the state remotes per player a second stay under budget",
		function()
			-- 30 players in one block for 60 s: two incidents each in sight (their steps move every 6 s), one event (moves
			-- every 8 s), a world boss fight (each fighter's standing moves every 4 s), two contracts with a still hero
			local players = 30
			local g = { inc = SendGate.new(Config.Net.stateKeep), ev = SendGate.new(Config.Net.stateKeep) }
			g.boss = SendGate.new(Config.Net.stateKeep)
			g.con = SendGate.new(Config.Net.stateKeep)
			local sent, before = 0, 0
			for tick = 0, 119 do -- 2 Hz
				local now = tick / 2
				for p = 1, players do
					-- IncidentUpdate (2 Hz before): one remote with the rows that changed
					local any = false
					for k = 1, 2 do
						local row = { p * 10 + k, (tick // 12) * 100, 1, tick // 12, 5, 90 - tick // 2, 1, 0 }
						if SendGate.due(g.inc, p * 10 + k, SendGate.rowKey(row, 6), now) then
							any = true
						end
					end
					before += 1
					sent += if any then 1 else 0
					-- ContractUpdate (2 Hz before)
					local list =
						{ { 4, 1, 3, 120, 0, 100, 0, 0, 0 }, { 7, tick // 20, 5, 80, 70, 70, 0, 0, 0 } }
					before += 1
					sent += if SendGate.due(g.con, p, SendGate.listKey(list), now) then 1 else 0
					if tick % 2 == 0 then
						-- EventState (1 Hz before, to everyone) and BossContribution (1 Hz before)
						before += 2
						if p == 1 then
							local evRow = { 3, 0, 0, 60 - tick // 2, tick // 16, 15, 1, 0, 0, 0, 0 }
							g.evSend = SendGate.due(g.ev, "all", SendGate.listKey({ evRow }, 4), now)
						end
						sent += if g.evSend then 1 else 0
						local b = { (tick // 8) * 37 + p, "Silver", p, players }
						sent += if SendGate.due(g.boss, p, SendGate.rowKey(b), now) then 1 else 0
					end
				end
			end
			local perPlayer = sent / players / 60
			check(
				perPlayer <= 1.5,
				string.format(
					"%.2f state packets a player a second (budget 1.5; before the pass %.2f)",
					perPlayer,
					before / players / 60
				)
			)
			check(
				has(
					SV .. "EventService.luau",
					'SendGate.due(eventGate, "all", SendGate.listKey(list, 4), now)'
				),
				"EventState gated"
			)
			check(has(SV .. "IncidentService.luau", "SendGate.rowKey(row, 6)"), "IncidentUpdate rows gated")
			check(
				has(SV .. "IncidentService.luau", "row = rowOf[inc]"),
				"an incident's row is built once a send"
			)
			check(
				has(SV .. "BossService.luau", 'Net.fire("BossContribution", hero.player, row)'),
				"BossContribution gated"
			)
			check(
				has(SV .. "ContractService.luau", "SendGate.due(contractGate, player"),
				"ContractUpdate gated"
			)
			check(
				has(SV .. "ContractService.luau", "SendGate.forget(contractGate, player) -- (polish pass 6)"),
				"an emptied contract list starts the gate over"
			)
			check(
				has(SV .. "MissionService.luau", "local b = bossOf[run]"),
				"the War-Frame packet once a run"
			)
			check(has(SV .. "MissionService.luau", "bossSent[player] = nil"), "and forgotten on leave")
		end
	)

	test("Polish pass 6 #14: Enemy.Delta and the combat events share one positions table a tick", function()
		local f = SV .. "EnemyService.luau"
		check(has(f, "if posTick == tickNo then") and has(f, "table.clear(posList)"), "kept and refilled")
		check(has(f, "tickNo += 1\n\t\t\tbroadcast(events)"), "one fill a 10 Hz tick")
	end)

	---------------------------------------------------------------------------
	-- Client: tables a frame, rays, effects
	---------------------------------------------------------------------------

	test(
		"Polish pass 6 #5: the drawn robots' list is one table a frame, a new one when a robot is taken away",
		function()
			local f = CL .. "Controllers/EnemyRenderer.luau"
			local each = body(f, "function EnemyRenderer.each()")
			check(string.find(each, "local out = {}", 1, true) == nil, "no table a call")
			check(string.find(each, "if eachFrame == frame then", 1, true) ~= nil, "kept for the frame")
			local _, n = string.gsub(src(f), "\teachDirty%(%)", "")
			check(n >= 4, string.format("%d take-away paths start a new list", n))
		end
	)

	test("Polish pass 6 #6: Enemy.Delta decodes into kept rows, the same rows as before", function()
		local rows = {}
		for i = 1, 40 do
			table.insert(rows, {
				id = i * 3,
				alive = true,
				x = i * 7.3,
				y = 2,
				z = -i * 4.1,
				health = 0.5,
				maxHealth = 1,
				state = 2,
				typeId = 3,
				flags = 5,
				yaw = 1.2,
				extra = 1,
			})
		end
		local spare = {}
		local map = {}
		local made = 0
		local diff = 0
		for k = 1, 6 do
			local b = EnemyBuffer.encodeFor(k, k * 0.1, rows :: any, 0, 0, 0, 1000, 60)
			local _, _, list = EnemyBuffer.decode(b)
			local before = #spare
			local seq, t, count = EnemyBuffer.decodeInto(b, map, spare)
			made += math.max(0, count - before)
			check(seq == k and math.abs(t - k * 0.1) < 1e-4 and count == #list, "same header and count")
			for _, r in list do
				local q = map[r.id]
				for key, v in r do
					if not q or q[key] ~= v then
						diff += 1
					end
				end
			end
			-- the renderer hands the rows back as it drops a snapshot
			for _, r in map do
				table.insert(spare, r)
			end
		end
		check(diff == 0, string.format("%d fields differ", diff))
		check(made <= 40, string.format("%d row tables made over 6 packets of 40 (240 before)", made))
		check(
			has(CL .. "Controllers/EnemyRenderer.luau", "EnemyBuffer.decodeInto(b, snap.rows, spareRows)"),
			"used"
		)
	end)

	test("Polish pass 6 #7: an effect's particle plan is built once and handed back the same", function()
		local L = Config.Fx.lib
		local n, same = 0, 0
		for element in L.elements do
			for _, moment in { "impact", "burst", "trail", "charge", "super" } do
				for _, share in { 0.5, 1 } do
					local a = FxPlan.plan(L, element, moment, share, 1.5)
					local b = FxPlan.planKept(L, element, moment, share, 1.5)
					n += 1
					local ok = #a == #b
					for i, e in a do
						ok = ok and b[i].kind == e.kind and b[i].count == e.count
					end
					if ok and FxPlan.planKept(L, element, moment, share, 1.5) == b then
						same += 1
					end
				end
			end
		end
		check(n > 20 and same == n, string.format("%d of %d plans the same and kept", same, n))
		check(table.isfrozen(FxPlan.planKept(L, "energy", "impact", 1, 1)), "kept plans are read only")
		check(FxPlan.trailKept(L, 40) == FxPlan.trailKept(L, 40), "trail points kept")
		-- any scale may come: the memo never grows past its cap
		for i = 1, FxPlan.MEMO_MAX + 50 do
			FxPlan.planKept(L, "energy", "impact", 1, i * 0.001)
		end
		check(#FxPlan.planKept(L, "energy", "impact", 1, 1) > 0, "still answers after starting over")
	end)

	test("Polish pass 6 #8: FxLib finds a pooled emitter by numbers, no strings on a hit", function()
		local f = CL .. "Fx/FxLib.luau"
		local fn = body(f, "local function emitterFor(")
		local hitAt = string.find(fn, "return hit.att, hit.pe", 1, true) or 0
		local strAt = string.find(fn, "quantize(color)", 1, true) or 0
		check(hitAt > 0 and strAt > hitAt, "the number lookup comes before any key string")
		check(not has(f, "FxPlan.plan(L, element"), "every moment uses the kept plan")
	end)

	test(
		"Polish pass 6 #9: the aim preview hides only what it stopped drawing, its pictures found once",
		function()
			local f = CL .. "Fx/AimPreview.luau"
			local draw = body(f, "function AimPreview.draw(")
			check(
				string.find(draw, "hideAll()", 1, true) == nil
					and string.find(draw, "hideUnused()", 1, true) ~= nil,
				"no hide-all a frame"
			)
			check(
				string.find(body(f, "local function show("), "FindFirstChild", 1, true) == nil,
				"no name lookup a frame"
			)
		end
	)

	test(
		"Polish pass 6 #15 #16 #17 #18: rays keep their filter lists and set them only on a change",
		function()
			local fx = CL .. "Fx/CombatFx.luau"
			check(
				not has(fx, "groundParams.FilterDescendantsInstances = skipList()"),
				"ground rays: no list a ray"
			)
			check(
				has(fx, "local SKIP_KEEP = 0.25") and has(fx, "skipFor(groundParams)"),
				"CombatFx keeps it 0.25 s"
			)
			local cc = CL .. "Controllers/CombatClient.luau"
			check(
				not has(cc, "rayParams.FilterDescendantsInstances = skipList()") and has(cc, "skipRays()"),
				"the aim"
			)
			local lc = CL .. "Controllers/LockClient.luau"
			check(not has(lc, "FilterDescendantsInstances = { city }\n\tlocal d"), "the lock's sight ray")
			check(
				-- (gaps122) the lock's camera offset keeps clear of walls through Client.CamClear (its own city-only
				-- cast) in place of its back ray
				(has(lc, "onlyCity(backParams, city)") or has(lc, "CamClear.cast("))
					and has(lc, "onlyCity(rayParams, city)"),
				"both lock rays"
			)
			local cam = CL .. "Controllers/CameraController.luau"
			check(
				has(cam, "pullFilter(player.Character :: Instance)")
					and has(cam, "pullFilter(char :: Instance)"),
				"camera pulls"
			)
		end
	)

	test("Polish pass 6 #19: a mission trip streams its landing in under the fade", function()
		local fn = body(SV .. "MissionService.luau", "local function travel(")
		local stream = string.find(fn, "RequestStreamAroundAsync", 1, true) or 0
		local delay = string.find(fn, "task.delay(FADE", 1, true) or 0
		check(stream > 0 and stream < delay, "the stream request goes before the fade's wait")
	end)

	test("Polish pass 6 #21 #22 #23: rows for heroes and players gone are dropped", function()
		check(has(SV .. "BuildingService.luau", "clashes[id] = nil"), "BuildingService clash lists swept")
		check(
			has(SV .. "SafehouseService.luau", "catching[player.UserId] = nil"),
			"SafehouseService fall rows"
		)
		check(
			has(SV .. "UnderwaterService.luau", "opened[player.UserId] = nil"),
			"UnderwaterService spent cooldowns"
		)
	end)
end
