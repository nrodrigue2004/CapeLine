-- The thirty-third polish pass (2026-11-26): how the world boss and story boss fights feel and read, end to end (Config.
-- Boss, BossSim, BossMath, BossService, WorldFx, the War-Frame and MissionService's scripted boss steps, the HQ boss
-- sim). No new feature, no save change. #0 is the table test: (a) every boss move's warning against a phone player's
-- reaction and the run out of it (Config.Enemies.telegraph and Config.Boss.telegraph, pass 27's rule), (b) a big boss
-- hit as a share of a typical hero's health at levels 15, 30 and 40 (pass 23's curve). BALANCE_REPORT=1 prints both.
-- The list is notes/Polish Pass.md ("Thirty-third pass"); the Studio checks are notes/Tasks.md 3100-3149. Called from
-- tests/run.luau:
--   require("./polish_pass33_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 33" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local BossSim = require("../src/shared/BossSim")
	local Formulas = require("../src/shared/Formulas")
	local Rng = require("../src/shared/Rng")
	local Sim = require("./balance_sim")
	local B = Config.Boss
	local TG = Config.Enemies.telegraph
	local AIR = Config.Move.air.max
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

	---------------------------------------------------------------------------
	-- #0 (a) every boss move's warning: seconds to spare after a phone player's reaction and the way out of it
	---------------------------------------------------------------------------
	-- The way out, by shape (the slowest hero that can be in it; pass 27's rule):
	-- * ring: from where a melee hero stands (Boss.telegraph.stand) out past its edge; a leap's ring is on its kiter
	-- * cone, gust: the shorter of back out past its reach or sideways out of its arc (behind it for an arc of 180+)
	-- * circles, zones (on a hero when warned): its radius; lines: half the width
	-- * pull: out of the nova against the drag (Boss.pull.drag)
	-- * homing, tether: far enough that a shot following `track` of the move lands r off: r / (1 - track)
	-- * column (the swat at a hero hovering by its body): out of its radius from the stand, in the air
	-- * wave: a jump as the crest reaches a hero at the stand
	-- Ground moves at a run (a swim at the Leviathan, fought from the water); homing shots and the swat only ever aim at
	-- an airborne hero, so at the slowest air steer (Config.Move.air.max).
	local STAND = B.telegraph.stand
	local STORY_STAND = 5 -- a story boss is a robot (radius 3 or so, Enemies.melee.reach 2)
	local function telegraphs(): { any }
		local rows = {}
		local function add(boss: string, move: string, warn: number, esc: number, speed: number)
			local need = TG.react + math.max(0, esc) / speed
			table.insert(rows, { boss = boss, move = move, warn = warn, need = need, spare = warn - need })
		end
		local ids = table.clone(B.order)
		table.insert(ids, "NullWarFrame")
		for _, id in ids do
			local c = B.bosses[id]
			local run = if c.below then TG.swim else TG.run
			for _, a in c.attacks do
				local s = a.shape
				if s == "ring" then
					-- a leap's ring lands on its kiter; every other ring is round its feet
					add(id, a.id, a.warn, if a.leap then a.r else a.r - STAND, run)
				elseif s == "cone" or s == "gust" then
					local side = if a.arc >= 180 then STAND else STAND * math.sin(math.rad(a.arc / 2))
					add(id, a.id, a.warn, math.min(a.r - STAND, side), if s == "gust" then AIR else run)
				elseif s == "circles" or s == "zone" then
					add(id, a.id, a.warn, a.r, run)
				elseif s == "lines" then
					add(id, a.id, a.warn, a.width / 2, run)
					if a.sweep then
						-- (2026-12-25) a sweeping beam's next lanes warn shorter: out of one's width, or a leap over it
						add(id, a.id .. " (next lane)", a.sweep.lead, a.width / 2, run)
					end
				elseif s == "pull" then
					add(id, a.id, a.warn, a.nova - STAND, run - B.pull.drag)
				elseif s == "homing" then
					add(id, a.id, a.warn, a.r / (1 - (a.track or 0)), AIR) -- (2026-12-25: a vent under a climber has no track)
				elseif s == "grab" then
					add(id, a.id, a.warn, a.r / (1 - a.track), run) -- (2026-12-25) its hand follows part of the move
				elseif s == "shake" then
					add(id, a.id, a.warn, 0, run) -- (2026-12-25) hold on: a button, no way to go
				elseif s == "tether" then
					add(id, a.id, a.warn, a.r / (1 - a.track), run)
				elseif s == "column" then
					add(id, a.id, a.warn, a.r - STAND, AIR)
				elseif s == "wave" then
					add(id, a.id, a.warn + (STAND - a.from) / a.speed, 0, run)
				else
					error("a boss shape the table does not know: " .. tostring(s))
				end
			end
			local o = c.objectives
			if o.fire then
				add(id, "(" .. o.kind .. " shell)", o.fire.warn, o.fire.r, run)
			end
		end
		-- the story bosses' scripted moves (Config.Story.bossScripts; the prologue's Skylance, Config.Story.opening.boss)
		local function script(name: string, K: any)
			for key, a in K.attacks or {} do
				local s = a.shape
				if s == "ring" then
					add(name, key, a.warn, if a.onHero then a.r else a.r - STORY_STAND, TG.run)
				elseif s == "circles" then
					add(name, key, a.warn, a.r, TG.run)
				elseif s == "lines" then
					add(name, key, a.warn, a.width / 2, TG.run)
				end
			end
			if K.dash and K.dash.warn then
				add(name, "dash", K.dash.warn, K.dash.width / 2, TG.run)
			end
			if K.rain and K.rain.warn then
				add(name, "rain", K.rain.warn, K.rain.r, TG.run)
			end
			if K.cyclone and K.cyclone.warn then
				add(name, "cyclone", K.cyclone.warn, K.cyclone.r - STORY_STAND, TG.run)
			end
		end
		script("prologue", Config.Story.opening.boss)
		local names = {}
		for name in Config.Story.bossScripts do
			table.insert(names, name)
		end
		table.sort(names)
		for _, name in names do
			script("story " .. name, Config.Story.bossScripts[name])
		end
		-- the HQ boss sim's slam: a ring on the hero, landing slamWarn after it is drawn
		local H = Config.Hq.bossSim
		add("HQ boss sim", "slam", H.slamWarn, H.slamRadius, TG.run)
		return rows
	end

	test("Polish pass 33 #0a: every boss move shows long enough to react and get out on a phone", function()
		local rows = telegraphs()
		check(#rows >= 110, "the table has every boss move (" .. #rows .. ")")
		if REPORT then
			print(
				"\nPass 33 boss telegraphs (react "
					.. TG.react
					.. " s, run "
					.. TG.run
					.. ", swim "
					.. TG.swim
					.. ", air "
					.. AIR
					.. ", stand "
					.. STAND
					.. "):"
			)
			print(string.format("%-20s %-18s %6s %6s %6s", "boss", "move", "warn", "need", "spare"))
			for _, r in rows do
				print(string.format("%-20s %-18s %6.2f %6.2f %6.2f", r.boss, r.move, r.warn, r.need, r.spare))
			end
		end
		for _, r in rows do
			check(r.spare >= -1e-9, string.format("%s %s: %.2f s to spare", r.boss, r.move, r.spare))
		end
	end)

	---------------------------------------------------------------------------
	-- #0 (b) a big boss hit against a typical hero's health at 15, 30 and 40
	---------------------------------------------------------------------------
	local function hpOf(L: number, classId: string?): number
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
	local function frailest(L: number): number
		local lo = math.huge
		for _, id in classes do
			lo = math.min(lo, hpOf(L, id))
		end
		return lo
	end
	local function hit(L: number, coeff: number): number
		return (B.scale.dmgBase + B.scale.dmgPerLevel * L) * coeff
	end
	-- the biggest world boss coefficient that is not a marked "get out" move (a phase hazard, the pillars' laser)
	local function biggest(markedToo: boolean): number
		local most = 0
		for _, id in B.order do
			for _, a in B.bosses[id].attacks do
				if markedToo or not (a.hazard or a.cover) then
					most = math.max(most, a.coeff)
				end
			end
		end
		return most
	end

	-- (2026-12-25: by its name, not its place in the list)
	local function warLaser(): any
		for _, a in B.bosses.NullWarFrame.attacks do
			if a.id == "ChargeLaser" then
				return a
			end
		end
		return nil
	end

	test(
		"Polish pass 33 #0b: a typical hero survives 3 to 5 big boss hits at levels 15, 30 and 40",
		function()
			local enr = B.bosses.RustjawPrime.counters.enrage.dmg
			if REPORT then
				print(
					"\nPass 33 boss hits (share of a hero's health; a big hit is coeff 2.0, the typical hero is x1.0):"
				)
				print(
					string.format(
						"%5s %8s %8s %8s %8s %10s %10s",
						"level",
						"frail",
						"typical",
						"tough",
						"enraged",
						"top move",
						"7 below"
					)
				)
			end
			for _, L in { 15, 30, 40 } do
				local typical = hpOf(L, nil)
				local share = hit(L, 2.0) / typical
				check(
					share >= 1 / 5 and share <= 1 / 3,
					string.format(
						"level %d: a big hit is %.0f%% of a typical hero (3 to 5 to down)",
						L,
						share * 100
					)
				)
				local frail = hit(L, 2.0) / frailest(L)
				check(
					frail <= 0.34,
					string.format("level %d: %.0f%% of the frailest archetype", L, frail * 100)
				)
				-- the biggest move that is not marked, enraged, on the frailest hero 7 levels under the boss (one more is
				-- capped at Boss.newHero.maxHit): never more than half its health
				local worst = hit(L, biggest(false) * enr) / frailest(L - 7)
				check(worst <= 0.5, string.format("level %d: the worst unmarked hit %.0f%%", L, worst * 100))
				-- a marked move (a hazard, the War-Frame's laser) enraged on the frailest hero at its level: never a one-shot
				local marked = hit(L, math.max(biggest(true), warLaser().coeff) * enr) / frailest(L)
				check(marked < 0.6, string.format("level %d: the worst marked hit %.0f%%", L, marked * 100))
				if REPORT then
					local tough = 0
					for _, id in classes do
						tough = math.max(tough, hpOf(L, id))
					end
					print(
						string.format(
							"%5d %7.0f%% %7.0f%% %7.0f%% %7.0f%% %9.0f%% %9.0f%%",
							L,
							frail * 100,
							share * 100,
							hit(L, 2.0) / tough * 100,
							share * enr * 100,
							marked * 100,
							worst * 100
						)
					)
				end
			end
			check(warLaser() ~= nil and warLaser().cover, "the War-Frame's laser row")
		end
	)

	---------------------------------------------------------------------------
	-- the sims below: a boss on flat ground at 0, run in 0.1 s steps from its fight's start
	---------------------------------------------------------------------------
	local function newBoss(id: string, hp: number?): any
		local sim = BossSim.new(Config, id, 0, 0, 0, hp or 1e7, 20, 0, Rng.new(7))
		BossSim.step(sim, B.schedule.landing + 0.05, {})
		return sim
	end
	local function run(sim: any, heroes: { any }, secs: number, onEvent: (any) -> ())
		local t = sim.lastStep
		local to = t + secs
		while t < to and sim.state == "fight" do
			t += 0.1
			BossSim.step(sim, t, heroes)
			for _, ev in BossSim.drain(sim) do
				onEvent(ev)
			end
		end
	end
	local function hitIds(ev: any): { [number]: boolean }
		local out = {}
		for _, h in ev.hits or {} do
			out[h[1]] = true
		end
		return out
	end
	local function box(x: number, z: number, sx: number, sz: number, top: number, id: number): any
		return { id = id, x = x, z = z, sx = sx, sz = sz, top = top, pinned = false }
	end
	local function wallsOf(list: { any }): (number, number, number) -> { any }
		return function(_x: number, _z: number, _r: number)
			return list
		end
	end

	---------------------------------------------------------------------------
	-- #1 a building between the boss's body and a hero stops its stomps, swipes, beams and pulls
	---------------------------------------------------------------------------
	test("Polish pass 33 #1: a standing building shelters a hero from the boss's body strikes", function()
		local sim = newBoss("RustjawPrime")
		-- a wall 22 to 26 studs north of it, 40 tall; the hero behind it at 30, another in the open at 30 east, a third
		-- on that wall's roof (exposed)
		sim.walls = wallsOf({ box(0, 24, 30, 4, 40, 1) })
		local open = { id = 1, x = 30, y = 3, z = 0, alive = true }
		local behind = { id = 2, x = 0, y = 3, z = 30, alive = true }
		local stomps, sheltered, opened = 0, 0, 0
		run(
			sim,
			{ open, behind },
			120,
			function(ev) -- (2026-12-25: 40 s; it has more attacks to go through now)
				if ev.k == "strike" and ev.a == "Stomp" then
					stomps += 1
					local ids = hitIds(ev)
					if ids[1] then
						opened += 1
					end
					if not ids[2] then
						sheltered += 1
					end
				end
			end
		)
		check(stomps >= 2, "it stomped (" .. stomps .. ")")
		check(opened == stomps, "the hero in the open takes every stomp")
		check(sheltered == stomps, "the hero behind the building takes none")
		local p = { x = 0, z = 0 }
		check(BossSim.sheltered(sim, p.x, p.z, behind), "behind the wall: sheltered")
		check(not BossSim.sheltered(sim, p.x, p.z, open), "in the open: not")
		check(
			not BossSim.sheltered(sim, p.x, p.z, { id = 3, x = 0, y = 43, z = 24, alive = true }),
			"on its roof: not (the roof is under the hero)"
		)
		-- a building the boss stands in (it is plowing through it) shelters nobody
		sim.walls = wallsOf({ box(0, 10, 40, 30, 60, 2) })
		check(not BossSim.sheltered(sim, 0, 0, behind), "its own building is no cover")
		-- no city (tests, the War-Frame's pocket): nothing changes
		sim.walls = nil
		check(not BossSim.sheltered(sim, 0, 0, behind), "no walls: no cover")
		check(
			has(SV .. "BossService.luau", "sim.walls = function(x: number, z: number, r: number)"),
			"BossService gives every world boss the standing buildings"
		)
	end)

	---------------------------------------------------------------------------
	-- #2 rocks and shells reach a hero on a roof or a quarry terrace; floor zones lie on the floor under the hero
	---------------------------------------------------------------------------
	test("Polish pass 33 #2: ground circles and floor zones measure from the floor under the hero", function()
		local sim = newBoss("RustjawPrime")
		sim.walls = wallsOf({ box(60, 0, 20, 20, 20, 1) })
		check(BossSim.floorUnder(sim, 60, 23, 0) == 20, "on the roof: the roof")
		check(BossSim.floorUnder(sim, 60, 15, 0) == 0, "under the roof (inside): the ground")
		check(BossSim.floorUnder(sim, 100, 23, 0) == 0, "beside it: the ground")
		local roof = { id = 1, x = 60, y = 23, z = 0, alive = true }
		local flier = { id = 2, x = -60, y = 45, z = 0, alive = true }
		local shellsOnRoof, shellsOnFlier = 0, 0
		run(sim, { roof, flier }, 60, function(ev)
			if ev.k == "strike" and ev.src == "cannon" then
				local ids = hitIds(ev)
				if ids[1] then
					shellsOnRoof += 1
				end
				if ids[2] then
					shellsOnFlier += 1
				end
			end
		end)
		check(
			shellsOnRoof >= 1,
			"the shoulder cannons' shells reach a hero on a roof (" .. shellsOnRoof .. ")"
		)
		check(shellsOnFlier == 0, "and still miss a flier over open ground")
		-- the Lumen Maw in the quarry: a hero on a terrace 30 up takes its shard spikes
		local maw = newBoss("LumenMaw")
		maw.ground = function(x: number, _z: number): number
			return if x > 50 then 30 else 0
		end
		local terrace = { id = 1, x = 80, y = 33, z = 0, alive = true }
		local spikes = 0
		run(maw, { terrace }, 40, function(ev)
			if ev.k == "strike" and ev.a == "ShardSpikes" and hitIds(ev)[1] then
				spikes += 1
			end
		end)
		check(spikes >= 1, "shard spikes reach the terrace (" .. spikes .. ")")
		-- a lava pool on the terrace ticks a hero standing in it, not one hovering over the pit; a storm cloud in the sky
		-- keeps its height from the boss's ground
		local zsim = newBoss("QuarryTitan")
		zsim.ground = maw.ground
		local now = zsim.lastStep
		zsim.zones = {
			{
				a = "LavaFloor",
				points = { { 80, 0 } },
				r = 26,
				lo = -4,
				hi = 8,
				untilT = now + 9,
				nextTick = now,
				tick = 1,
				coeff = 0.35,
			},
			{
				a = "LavaFloor",
				points = { { -80, 0 } },
				r = 26,
				lo = -4,
				hi = 8,
				untilT = now + 9,
				nextTick = now,
				tick = 1,
				coeff = 0.35,
			},
		}
		BossSim.zoneTicks(zsim, now, {
			{ id = 1, x = 80, y = 33, z = 0, alive = true },
			{ id = 2, x = -80, y = 30, z = 0, alive = true },
		})
		local ticked = {}
		for _, ev in BossSim.drain(zsim) do
			if ev.k == "tick" then
				for id in hitIds(ev) do
					ticked[id] = true
				end
			end
		end
		check(ticked[1] == true, "lava on the terrace ticks the hero on it")
		check(ticked[2] == nil, "a hero hovering 30 over the pit's lava is not in it")
		check(
			has(SV .. "BossService.luau", 'if FG or sim.cfg.arena == "OldQuarry" then'),
			"the Lumen Maw gets the quarry's ground"
		)
	end)

	---------------------------------------------------------------------------
	-- #3 passers-by are never its marks while others fight it
	---------------------------------------------------------------------------
	test(
		"Polish pass 33 #3: it aims at, walks to and leaps onto the heroes fighting it, not passers-by",
		function()
			local sim = newBoss("RustjawPrime")
			local fighter = { id = 1, x = 30, y = 3, z = 0, alive = true, fights = true }
			local passer = { id = 2, x = 0, y = 3, z = 250, alive = true, fights = false }
			local aimedAtPasser, leaps = 0, 0
			run(sim, { fighter, passer }, 80, function(ev)
				if ev.k == "warn" then
					if ev.leap then
						leaps += 1
					end
					for _, pt in ev.points or {} do
						if
							type(pt[1]) == "number"
							and (pt[1] - passer.x) ^ 2 + (pt[2] - passer.z) ^ 2 < 30 * 30
						then
							aimedAtPasser += 1
						end
					end
				end
			end)
			check(aimedAtPasser == 0, "no circle or shell lands on the passer-by (" .. aimedAtPasser .. ")")
			check(leaps == 0, "no leap onto a hero 250 studs off who is not fighting it")
			check(sim.z < 20, string.format("it stays on its fighter (z %.0f)", sim.z))
			-- the same hero fighting it from afar draws the gap closer, as before
			local s2 = newBoss("RustjawPrime")
			local kiter = { id = 2, x = 0, y = 3, z = 400, alive = true, fights = true }
			local leapt = false
			run(s2, { kiter }, 40, function(ev)
				if ev.k == "warn" and ev.leap then
					leapt = true
				end
			end)
			check(leapt, "a kiter fighting it is leapt on")
			check(
				has(
					SV .. "BossService.luau",
					"local fights = l ~= nil and l.last ~= nil and now - l.last <= active"
				),
				"BossService marks who is fighting"
			)
		end
	)

	---------------------------------------------------------------------------
	-- #4 a hit across two phase lines still brings the War-Frame's phase-2 shield and drones
	---------------------------------------------------------------------------
	test(
		"Polish pass 33 #4: a phase skipped by one big hit still raises its shield and calls its drones",
		function()
			local sim = newBoss("NullWarFrame", 10000)
			BossSim.damage(sim, "body", 7000)
			local shield, summon = false, false
			for _, ev in BossSim.drain(sim) do
				shield = shield or ev.k == "shield"
				summon = summon or ev.k == "summon"
			end
			check(sim.phase == 3, "straight to phase 3")
			check(shield and sim.shield == B.bosses.NullWarFrame.shield.hits, "the shield went up")
			check(summon, "the drones were called")
		end
	)

	---------------------------------------------------------------------------
	-- #5 the pull: its drag in config, granted on the server, never on a Downed hero
	---------------------------------------------------------------------------
	test(
		"Polish pass 33 #5: the pull's drag is the config's, granted on the server, off for the Downed",
		function()
			check(B.pull.drag > 0 and B.pull.drag < TG.run, "a hero can always run out of it")
			local W = "src/client/Fx/WorldFx.luau"
			check(
				has(W, "root.CFrame += d.Unit * ((B.pull and B.pull.drag) or 10) * dt"),
				"WorldFx drags at the config's"
			)
			check(has(W, 'Players.LocalPlayer:GetAttribute("Downed") == true'), "never a Downed hero")
			check(not has(W, "d.Unit * 14 * dt"), "the written 14 is gone")
			check(
				has(SV .. "BossService.luau", "MoveGuard.grant(h, drag + 10)"),
				"the server grants the drag"
			)
		end
	)

	---------------------------------------------------------------------------
	-- #6 the fight's calls only near it
	---------------------------------------------------------------------------
	test("Polish pass 33 #6: PHASE, ENRAGED and the other calls only where the fight's bar shows", function()
		local W = "src/client/Fx/WorldFx.luau"
		check(has(W, "local function hearsFight(ev: { [string]: any }): boolean"), "the gate")
		check(
			has(W, "BossRange.hudNear(Config, s, p and p.X, p and p.Z, listed, true)"),
			"the bar's own rule"
		)
		check(
			has(W, 'if hears then\n\t\t\t\tCombatFx.banner("ENRAGED! GET IN CLOSE!", WARN, style)'),
			"ENRAGED is gated"
		)
		check(
			has(W, 'if hears then\n\t\t\tCombatFx.banner(string.format("PHASE %d!", ev.phase)'),
			"PHASE is gated"
		)
	end)

	---------------------------------------------------------------------------
	-- #7 the HQ boss sim's slam lands when its ring says
	---------------------------------------------------------------------------
	test("Polish pass 33 #7: the HQ boss sim's slam lands its drawn warning after the ring", function()
		local H = Config.Hq.bossSim
		check(
			H.slamWarn and math.abs(H.slamWarn / 0.5 - math.floor(H.slamWarn / 0.5 + 0.5)) < 1e-6,
			"whole 2 Hz ticks"
		)
		local Q = SV .. "HqService.luau"
		check(has(Q, "sim.slamLand = now + warnT"), "it keeps when the slam lands")
		check(has(Q, "H.bossSim.slamRadius, warnT }"), "and sends that warning")
		check(not has(Q, "H.bossSim.slamRadius, 1.2 }"), "not a written 1.2")
	end)

	---------------------------------------------------------------------------
	-- #8 the warnings in the table are the ones the sim sends
	---------------------------------------------------------------------------
	test("Polish pass 33 #8: the sim warns for as long as its config says", function()
		local sim = newBoss("RustjawPrime")
		local seen = {}
		run(sim, { { id = 1, x = 30, y = 3, z = 0, alive = true } }, 30, function(ev)
			if ev.k == "warn" and ev.src == "boss" then
				seen[ev.a] = seen[ev.a] or ev.t -- (2026-12-25: a sweep's next lanes come with their own lead)
			end
		end)
		for _, a in B.bosses.RustjawPrime.attacks do
			if seen[a.id] then
				check(math.abs(seen[a.id] - a.warn) < 1e-9, a.id .. " warns its config's " .. a.warn)
			end
		end
		check(seen.Stomp == B.bosses.RustjawPrime.attacks[1].warn, "the Stomp was seen")
	end)
end
