-- The thirty-fifth polish pass (2026-11-26): stealth and gadgets end to end, how they play and read (Config.Stealth,
-- Shared.StealthRules, EnemySim's awareness, StealthService, StealthClient, the PvP aim, GearService's gadgets,
-- GadgetClient and GadgetFx). No new feature, no save change. #0 is the table test: (a) how long a robot's "?" shows
-- before it goes "!" at each distance in front of a sneaking hero (pass 27's phone rule), (b) how long a hero who
-- sneaks up behind a robot has at takedown reach before the "?" takes the prompt away, (c) a cloak straight after a
-- cast, (d) a takedown's blow on every robot kind from behind and from above. PASS35_REPORT=1 prints them.
-- The list is notes/Polish Pass.md ("Thirty-fifth pass"); the Studio checks are notes/Tasks.md 3200-3249. Called from
-- tests/run.luau:
--   require("./polish_pass35_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 35" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local EnemySim = require("../src/shared/EnemySim")
	local StealthRules = require("../src/shared/StealthRules")
	local Status = require("../src/shared/Status")
	local Formulas = require("../src/shared/Formulas")
	local S = Config.Stealth
	local A = S.awareness
	local TG = Config.Enemies.telegraph
	local REPORT = process.env.PASS35_REPORT == "1"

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
	local CL = "src/client/Controllers/"

	-- a robot planted at (x, z) facing -Z (rooted: it neither walks nor turns away)
	local function planted(sim: any, kind: string, x: number?, z: number?): any
		local e = EnemySim.spawn(sim, kind, x or 0, 0, z or 0, 5)
		assert(e, "spawned " .. kind)
		e.yaw = 0
		Status.apply(e.status, "root", 1000, sim.now)
		return e
	end
	local SNEAK = StealthRules.visibility(S, true)
	local function sneaker(id: number, x: number, z: number): any
		return { id = id, x = x, y = 3, z = z, alive = true, quiet = true, vis = SNEAK }
	end

	-- seconds from a sneaking hero standing d studs in front (daylight) to the "?" and to the "!"
	local function frontTimes(d: number): (number?, number?)
		local sim = EnemySim.new(Config)
		local e = planted(sim, "BruteBot")
		local h = sneaker(1, 0, -d)
		local t, tq = 0, nil
		while t < 6 do
			t += 1 / 60
			EnemySim.step(sim, t, { h })
			if not tq and e.aware >= EnemySim.SUSPICIOUS then
				tq = t
			end
			if e.aware >= EnemySim.ALERTED then
				return tq, t
			end
		end
		return tq, nil
	end

	-- a sneak at sneak speed from 20 behind to `stop` studs behind, then standing: the seconds a takedown is open
	-- (in reach and unaware) before the "?" (math.huge: still open after 6 s)
	local SPEED = Config.Move.run.speed * S.sneak.speed
	-- flat studs behind a Brute (centre 4 up; the hero's root 3) where its touch (eye to chest) reaches
	local TOUCH = 2
	local function behindWindow(stop: number): (number, number?)
		local sim = EnemySim.new(Config)
		local e = planted(sim, "BruteBot")
		local h = sneaker(1, 0, 20)
		local t, first = 0, nil
		while t < 6 do
			t += 1 / 60
			if h.z > stop then
				h.z = math.max(stop, h.z - SPEED / 60)
			end
			EnemySim.step(sim, t, { h })
			if StealthRules.canTakedown(S, h.x, h.y, h.z, e) and e.aware == EnemySim.UNAWARE then
				first = first or t
			end
			if e.aware >= EnemySim.SUSPICIOUS then
				return if first then t - first else 0, t
			end
		end
		return math.huge, nil
	end

	-- a robot fighting a hero who cloaks straight after a cast (cloaked, still loud, as before the fix) or cloaked
	-- and quiet (the cloak now forgets the cast): think ticks it still targets the hero in 1 s, "aware" events
	local THINK = 6 -- 60 Hz steps to a robot's next think (10 Hz): it lets go on that think
	local function cloakFlip(loud: boolean): (number, number)
		local sim = EnemySim.new(Config)
		local e = planted(sim, "BruteBot")
		local h: any = { id = 9, x = 0, y = 3, z = -20, alive = true }
		local t = 0
		for _ = 1, 30 do
			t += 1 / 60
			EnemySim.step(sim, t, { h })
		end
		assert(e.target == 9, "the robot fights the hero")
		EnemySim.drainEvents(sim)
		h.cloak, h.vis, h.quiet = true, S.rogue.cloak.sight, if loud then nil else true
		local held, n = 0, 0
		for _ = 1, 60 do
			t += 1 / 60
			EnemySim.step(sim, t, { h })
			if e.target == 9 then
				held += 1
			end
		end
		for _, ev in EnemySim.drainEvents(sim) do
			if ev.k == "aware" then
				n += 1
			end
		end
		return held, n
	end

	-- a takedown's blow on robot kind `kind` from (hx, hy, hz) (the robot at the origin facing -Z, unaware): the old
	-- blow (the hero's place as `from`, the old amount) and the new (StealthRules.takedownAmount, no `from`)
	local function blow(
		kind: string,
		hx: number,
		hy: number,
		hz: number,
		newWay: boolean,
		bearer: boolean?
	): number?
		local sim = EnemySim.new(Config)
		local e = EnemySim.spawn(sim, kind, 0, 0, 0, 10)
		if not e then
			return nil
		end
		e.yaw = 0
		if bearer then
			local b = EnemySim.spawn(sim, "ShieldBearer", 0, 0, 3, 10) :: any
			b.yaw = math.pi -- behind the robot, its shield toward the hero
		end
		local share = StealthRules.takedownShare(S, e.cfg, false)
		if not share then
			return nil
		end
		local before = e.health
		local mit = e.cfg.mitigation or 0
		e.shieldUntil = 0
		if newWay then
			EnemySim.damage(sim, e.id, StealthRules.takedownAmount(e.cfg, e.health, e.maxHealth, share), 1)
		else
			local amount = if share >= 1
				then e.health / math.max(0.05, 1 - mit) + 1
				else e.maxHealth * share / math.max(0.05, 1 - mit)
			EnemySim.damage(sim, e.id, amount, 1, hx, hz)
		end
		local _ = hy
		return (before - math.max(0, e.health)) / (before * math.min(1, share))
	end

	---------------------------------------------------------------------------
	-- #0 the tables
	---------------------------------------------------------------------------
	test(
		"Polish pass 35 #0: the '?' before the '!', a sneak up behind, a cloak after a cast, every takedown",
		function()
			-- (a) the "?" shows at least awareness.grace before the "!" (before: 0.20-0.32 s within 20 studs)
			check(
				A.grace >= TG.react + S.ui.sendEvery,
				"grace covers a phone's reaction and the meter's send"
			)
			local BEFORE = { [5] = 0.32, [8] = 0.32, [12] = 0.20, [20] = 0.30, [30] = 0.50, [36] = 0.73 }
			local rows = {}
			for _, d in { 5, 8, 12, 20, 30, 36 } do
				local tq, ta = frontTimes(d)
				check(tq ~= nil and ta ~= nil, d .. " studs in front: '?' then '!'")
				if tq and ta then
					check(
						ta - tq >= A.grace - 0.11,
						string.format("%d studs: '?' %.2f s before '!'", d, ta - tq)
					)
					check(ta <= 2.5, d .. " studs: still found in the end (" .. ta .. " s)")
					table.insert(
						rows,
						string.format("| %d | %.2f | %.2f | %.2f |", d, BEFORE[d], ta - tq, ta)
					)
				end
			end
			-- (b) a sneak up from behind: the takedown is open until the hero bumps it (before: 0.10 s at reach)
			local w65 = behindWindow(6.5)
			check(w65 == math.huge, "6.5 behind: the takedown stays open (" .. tostring(w65) .. ")")
			local w4, at4 = behindWindow(TOUCH)
			check(at4 ~= nil and at4 < 3, "inside touch range it still notices the hero")
			check(w4 > 0, "after an open window at reach on the way in")
			-- (c) a cloak after a cast
			local heldLoud, nLoud = cloakFlip(true)
			local heldQuiet, nQuiet = cloakFlip(false)
			check(
				heldLoud <= THINK and nLoud <= 1,
				"cloaked while loud: let go (" .. heldLoud .. " ticks, " .. nLoud .. " events)"
			)
			check(heldQuiet <= THINK and nQuiet <= 1, "cloaked and quiet: let go")
			-- (d) a takedown's blow on every robot kind that can be taken down
			local bad = {}
			local trows = {}
			local kinds = {}
			for kind, row in Config.Enemies do
				if
					type(row) == "table"
					and row.ai
					and row.hp
					and StealthRules.takedownShare(S, row, false)
				then
					table.insert(kinds, kind)
				end
			end
			table.sort(kinds)
			for _, kind in kinds do
				for _, way in
					{
						{ "behind", 0, 3, 5, false },
						{ "above in front", 0, 11, -3, false },
						{ "behind a bearer", 0, 3, 6, true },
					}
				do
					local old = blow(kind, way[2], way[3], way[4], false, way[5])
					local new = blow(kind, way[2], way[3], way[4], true, way[5])
					if old and new then
						if new < 0.999 then
							table.insert(bad, kind .. " " .. way[1])
						end
						if old < 0.999 then
							table.insert(
								trows,
								string.format(
									"| %s | %s | %.0f%% | %.0f%% |",
									kind,
									way[1],
									old * 100,
									new * 100
								)
							)
						end
					end
				end
			end
			check(#bad == 0, "every takedown lands in full: " .. table.concat(bad, ", "))
			check(#trows > 0, "some blows fell short before (the table)")
			if REPORT then
				print("\n| Distance in front (sneaking, day) | '?' to '!' before | after | '!' at |")
				print(table.concat(rows, "\n"))
				print(
					string.format(
						"behind: open %s s at 6.5 (before 0.10); at %.1f noticed at %.2f s",
						tostring(w65),
						TOUCH,
						at4 or -1
					)
				)
				print(
					string.format(
						"cloak after a cast: targeted %d of 60 ticks, %d aware events (quiet: %d, %d)",
						heldLoud,
						nLoud,
						heldQuiet,
						nQuiet
					)
				)
				print("\n| Robot | Takedown | Before (share of what it should take) | After |")
				print(table.concat(trows, "\n"))
			end
		end
	)

	---------------------------------------------------------------------------
	test(
		"Polish pass 35 #1: a robot's back arc senses nothing short of touch; its sides still do, slowly",
		function()
			local e = { x = 0, y = 3, z = 0, yaw = 0 }
			check(StealthRules.sightRate(S, e, { x = 0, y = 3, z = 7, vis = SNEAK }) == 0, "7 behind: unseen")
			check(
				StealthRules.sightRate(S, e, { x = 1.5, y = 3, z = 6, vis = SNEAK }) == 0,
				"behind and a little aside: unseen"
			)
			check(
				StealthRules.sightRate(S, e, { x = 7, y = 3, z = 0.5, vis = SNEAK }) > 0,
				"7 beside it: sensed slowly"
			)
			check(
				StealthRules.sightRate(S, e, { x = 0, y = 3, z = 3, vis = SNEAK }) > 0,
				"touch range: noticed"
			)
			check(
				StealthRules.inBackArc(S, 0, 0, 5) and not StealthRules.inBackArc(S, 0, 5, 0),
				"the back arc rule"
			)
			check(
				has("src/shared/StealthRules.luau", "StealthRules.inBackArc(S, e.yaw, dx, dz, flat)"),
				"sightRate uses it"
			)
		end
	)

	test(
		"Polish pass 35 #2: the grace; a noise right by it, a search and a takedown's thud still alert at once",
		function()
			-- a cast right by it alerts it at once (noise.alert)
			local sim = EnemySim.new(Config)
			local e = planted(sim, "BruteBot")
			EnemySim.noise(sim, 0, 3, 5, S.noise.cast, 3, nil, S.noise.alert)
			check(e.aware == EnemySim.ALERTED, "a cast right by it: '!' at once")
			-- a robot searching (it lost a hero) sees it again with no grace
			local sim2 = EnemySim.new(Config)
			local r = planted(sim2, "BruteBot")
			r.aware, r.sus, r.lookUntil = EnemySim.SUSPICIOUS, 0.6, 99
			local h = sneaker(4, 0, -10)
			local t = 0
			local at = nil
			while t < 2 do
				t += 1 / 60
				EnemySim.step(sim2, t, { h })
				if r.aware >= EnemySim.ALERTED then
					at = t
					break
				end
			end
			check(
				at ~= nil and at < A.grace,
				"a searching robot finds it again at once (" .. tostring(at) .. ")"
			)
			-- a noise's "?" carries its own grace start
			local sim3 = EnemySim.new(Config)
			local q = planted(sim3, "BruteBot")
			EnemySim.noise(sim3, 0, 3, -10, S.noise.takedown, 3, nil, nil)
			check(q.aware == EnemySim.SUSPICIOUS and q.susAt == sim3.now, "a thud's '?' starts the grace")
			check(
				has("src/shared/EnemySim.luau", "now - (e.susAt or -math.huge) >= (A.grace or 0)"),
				"sense waits it out"
			)
		end
	)

	test(
		"Polish pass 35 #3: a cloaked hero is never taken by distance, a boss's turn or a rebalance",
		function()
			local sim = EnemySim.new(Config)
			local e = planted(sim, "BruteBot")
			local h: any = { id = 5, x = 0, y = 3, z = -10, alive = true, cloak = true, vis = 0.08 }
			local t = 0
			for _ = 1, 30 do
				t += 1 / 60
				EnemySim.step(sim, t, { h })
			end
			check(e.target == nil, "a cloaked (loud) hero 10 studs off is never picked")
			h.z = -3.5
			for _ = 1, 12 do
				t += 1 / 60
				EnemySim.step(sim, t, { h })
			end
			check(e.target == 5, "bumped into, it is")
			local boss = { x = 0, y = 0, z = 0, maxHealth = 100, threat = { [7] = { 1000, 0 } } }
			check(
				EnemySim.bossTurn(Config, boss, 1, { { id = 7, x = 0, y = 0, z = 5, alive = true } }, 0, 100)
					~= nil,
				"a boss turns to the hero hurting it"
			)
			check(
				EnemySim.bossTurn(
					Config,
					boss,
					1,
					{ { id = 7, x = 0, y = 0, z = 5, alive = true, cloak = true } },
					0,
					100
				) == nil,
				"but never to a cloaked one"
			)
			check(has("src/shared/EnemySim.luau", "and not h.cloak -- (polish pass 35)"), "nor a rebalance")
		end
	)

	test(
		"Polish pass 35 #4 #5: every hit is loud and breaks the cloak; the cloak forgets the fight before it",
		function()
			local C = SV .. "CombatService.luau"
			local St = SV .. "StealthService.luau"
			local _, n = string.gsub(src(C), "hero.loudAt = os.clock%(%)", "")
			check(n >= 2, "moveHit and burst mark the hero loud when they hit (" .. n .. ")")
			check(
				has(St, "local cast = math.max(hero.lastCast or 0, hero.loudAt or 0)"),
				"StealthService reads it"
			)
			local _, m = string.gsub(src(St), "st.loudUntil = now", "")
			check(m >= 3, "cloak, vanish (and the guise) forget loud (" .. m .. ")")
			check(has(SV .. "HeroService.luau", "loudAt: number?"), "the hero row has it")
		end
	)

	test("Polish pass 35 #6: a takedown lands in full past guards, covers and set-hit robots", function()
		local sim = EnemySim.new(Config)
		local e = planted(sim, "ShieldBearer")
		local killed =
			EnemySim.damage(sim, e.id, StealthRules.takedownAmount(e.cfg, e.health, e.maxHealth, 1), 1)
		check(killed, "a Shield Bearer from above in front (no `from`): down")
		-- an event robot's gap rule only raises a new hero's hit (nothing for a takedown to undo)
		local gap = Formulas.gapHit(Config, 1, 30, 5, Config.Events.newHero)
		check(gap >= 1, "a level 30 event robot takes a level 5 hero's hit as bigger, never smaller")
		local elite = StealthRules.takedownAmount({ mitigation = 0.15 }, 900, 1000, 0.4)
		check(math.abs(elite * 0.85 - 400) < 1e-6, "an elite takes its share through mitigation")
		-- a set-hits robot (the opening's drones) is ended by a kill
		local sim2 = EnemySim.new(Config)
		local d = planted(sim2, "SparkDrone")
		d.hitLife = 4
		local St = SV .. "StealthService.luau"
		check(has(St, "r.hitLife = nil"), "a kill takedown clears the set hits")
		d.hitLife = nil
		check(
			EnemySim.damage(sim2, d.id, StealthRules.takedownAmount(d.cfg, d.health, d.maxHealth, 1), 1),
			"and it is down"
		)
		check(has(St, "EnemyService.damage(id, amount, hero.id, nil)"), "no `from`: guard and cover pass")
	end)

	test(
		"Polish pass 35 #7 #8 #9: unaware robots only, no blow from the Downed, no prompt in the cooldown",
		function()
			local e = { x = 0, y = 3, z = 0, yaw = 0, aware = 1, cfg = Config.Enemies.BruteBot }
			local ok, why = StealthRules.canTakedown(S, 0, 3, 5, e)
			check(not ok and why == "aware", "a '?' robot is refused, as the device's prompt never offers it")
			-- a takedown's thud turns the robots by it: none of them can be chained now
			local sim = EnemySim.new(Config)
			local robots = {}
			for i = 1, 4 do
				table.insert(robots, planted(sim, "BruteBot", (i - 1) * 6, 0))
			end
			EnemySim.noise(sim, 0, 3, 0, S.noise.takedown, 1, nil, nil)
			local chained = 0
			for _, r in robots do
				if r.aware == EnemySim.SUSPICIOUS and StealthRules.canTakedown(S, r.x, 3, r.z + 5, r) then
					chained += 1
				end
			end
			check(chained == 0, "no robot the thud turned can be taken down (" .. chained .. ")")
			check(
				has(SV .. "StealthService.luau", "not hero.alive or hero.downed then"),
				"Downed in the beat: no blow"
			)
			local SC = CL .. "StealthClient.luau"
			check(has(SC, "os.clock() >= takedownReady"), "no prompt inside the cooldown")
			check(has(SC, 'data.k == "refused" and data.why ~= "cooldown"'), "a refusal lets you press again")
		end
	)

	test(
		"Polish pass 35 #10: the server's sneak pace (a hacked walk or a faked move mode is not quiet)",
		function()
			local walk = Config.Move.run.speed * S.sneak.speed
			check(StealthRules.sneakPace(S, walk, walk), "a sneak's walk")
			check(StealthRules.sneakPace(S, walk * 1.3 + 1, walk * 1.3), "a hasted sneak's walk")
			check(not StealthRules.sneakPace(S, Config.Move.run.speed, walk), "a run is not")
			check(not StealthRules.sneakPace(S, 60, walk), "nor flying low")
			check(
				has(SV .. "StealthService.luau", "local paced = st.sneak and pos ~= nil and paceOk("),
				"the tick uses it"
			)
			check(has(SV .. "StealthService.luau", "table.clear(st.trail)"), "counted from the crouch")
		end
	)

	test(
		"Polish pass 35 #11 #12: PvP: a cloak flagged mid-way is cut; auto-aim and lock only within the shimmer",
		function()
			local C = S.rogue.cloak
			check(
				StealthRules.cloakEnd(S, 10, 10 + C.time, true) == 10 + C.pvpTime,
				"flagged mid-cloak: pvpTime"
			)
			check(StealthRules.cloakEnd(S, 10, 10 + C.time, false) == 10 + C.time, "unflagged: kept")
			check(StealthRules.cloakEnd(S, 10, 11, true) == 11, "never longer")
			check(
				has(SV .. "StealthService.luau", "StealthRules.cloakEnd(S, st.cloakAt, st.cloakUntil"),
				"the tick cuts it"
			)
			check(
				StealthRules.aimable(S, true, C.shimmer - 1)
					and not StealthRules.aimable(S, true, C.shimmer + 1),
				"the shimmer"
			)
			check(StealthRules.aimable(S, false, 500), "uncloaked: anywhere")
			check(has(CL .. "PvpClient.luau", "function PvpClient.aimTargets"), "PvpClient.aimTargets")
			check(has(CL .. "CombatClient.luau", "PvpClient.aimTargets(origin)"), "auto-aim uses it")
			local _, n = string.gsub(src(CL .. "LockClient.luau"), "PvpClient.aimTargets%(%)", "")
			check(n == 2, "the lock's scan and its live position use it")
		end
	)

	test(
		"Polish pass 35 #13 #14 #15: gadgets: the cast's gate, seen only near in the phase, the hook's line",
		function()
			local G = SV .. "GearService.luau"
			check(
				has(
					G,
					'HeroService.disabled(hero) or hero.traveling or hero.scene == "creator" or hero.carry'
				),
				"no gadget Downed, stunned, travelling, in the creator or carrying"
			)
			check(type(Config.Gear.gadgetSeen) == "number" and Config.Gear.gadgetSeen >= 150, "a seen range")
			check(
				has(G, "EnemyService.soloKey(oh) == key and (at - pos).Magnitude <= G.gadgetSeen"),
				"near, same phase"
			)
			check(has(G, "ok = false, miss = true"), "a hook's miss is told")
			check(has("src/client/Fx/GadgetFx.luau", "function GadgetFx.hook("), "the hook's line")
			local GC = CL .. "GadgetClient.luau"
			check(has(GC, "GadgetFx.hook(owner, at, G.GrapplingHook.time)"), "drawn for everyone's hook")
			check(has(GC, 'data.miss and data.kind == "GrapplingHook"'), "and a miss shows it went")
			for kind in Config.Gear.gadgets do
				check(table.find(Config.Gear.gadgetOrder, kind) ~= nil, kind .. " is in the order")
			end
		end
	)
end
