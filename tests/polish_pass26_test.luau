-- The twenty-sixth polish pass (2026-11-26): movement end to end, the feel and the edge cases (the five mobility picks
-- and their travel, stamina and boost, landings, walls and roofs, the server's speed budget, crossing districts and
-- climbing towers, the camera at speed, touch and pad paths, phone cost of the movement effects). No new feature, no
-- save change. #0 is the travel table: per pick at levels 1, 15 and 40 (ranks 0, 2 and 5) the time and stamina to
-- cross Downtown, climb the tallest roof and fly or run the city edge to edge, and the largest legit speed against
-- MoveGuard's budget (MoveMath.guardCap x tolerance). The list is notes/Polish Pass.md ("Twenty-sixth pass"); the
-- Studio checks are notes/Tasks.md 2750-2799. Called from tests/run.luau:
--   require("./polish_pass26_test")({ test = test, check = check, Config = Config, world = world })
-- ONLY="Polish pass 26" runs just these.

return function(T: any)
	local test, check, Config, world = T.test, T.check, T.Config, T.world
	local fs = require("@lune/fs")
	local MoveMath = require("../src/shared/MoveMath")
	local MoveCheck = require("../src/shared/MoveCheck")
	local MoveRanks = require("../src/shared/MoveRanks")
	local ClimbMath = require("../src/shared/ClimbMath")
	local SwingMath = require("../src/shared/SwingMath")
	local CinemaPlan = require("../src/shared/CinemaPlan")
	local M = Config.Move
	local S = Config.Safety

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
	-- the body of a function in a file: from its header to the next top-level `end`
	local function body(path: string, header: string): string
		local s = src(path)
		local a = string.find(s, header, 1, true)
		if not a then
			return ""
		end
		local b = string.find(s, "\nend\n", a, true) or #s
		return string.sub(s, a, b)
	end
	local MC = "src/client/Controllers/MoveController.luau"
	local CAM = "src/client/Controllers/CameraController.luau"
	local MFX = "src/client/Fx/MoveFx.luau"
	local MG = "src/server/Services/MoveGuard.luau"

	-- a pick's numbers at a hero level: the ranks it can have trained by then, and the level perks
	local function rankAt(level: number): number
		local n = 0
		for _, lv in M.ranks.levels do
			if level >= lv then
				n += 1
			end
		end
		return n
	end
	local function cfgFor(pick: string, level: number): any
		local cfg = MoveRanks.config(M, pick, rankAt(level))
		if pick == "flight" and level >= cfg.mobility.flight.up.boostLevel then
			local c = table.clone(cfg)
			c.flight = table.clone(cfg.flight)
			c.flight.boost = math.max(cfg.flight.boost, cfg.mobility.flight.up.boost)
			cfg = c
		end
		return cfg
	end

	---------------------------------------------------------------------------
	-- #0 the travel table
	---------------------------------------------------------------------------
	local DT = 1 / 30
	-- Flight with Boost held the whole way (MoveMath.boostGate, as the device): flat `dist` or straight up `height`
	local function flightRun(cfg: any, dist: number, height: number): (number, number, number)
		local vx, vy, vz = 0, 0, 0
		local x, y = 0, 0
		local st, on, spent, idle = cfg.stamina.max, false, false, 99
		local least, t = st, 0
		local up = height > 0
		while t < 400 do
			if on and st <= 0 then
				spent = true
			end
			local want = MoveMath.boostGate(cfg, st, on, spent)
			local b
			vx, vy, vz, b = MoveMath.flightStep(cfg, vx, vy, vz, y, st, {
				wishX = if up then 0 else 1,
				wishY = if up then 1 else 0,
				wishZ = 0,
				vertical = if up then 1 else 0,
				boost = want,
				omni = true,
				forward = 1,
			}, DT)
			on = b
			st = MoveMath.staminaStep(cfg, st, false, b, DT, idle)
			idle = if b then 0 else idle + DT
			least = math.min(least, st)
			x += vx * DT
			y += vy * DT
			t += DT
			if (up and y >= height) or (not up and x >= dist) then
				break
			end
		end
		return t, cfg.stamina.max - least, math.sqrt(vx * vx + vy * vy + vz * vz)
	end
	local function speedRun(cfg: any, dist: number): number
		local s, x, t = cfg.run.speed, 0, 0
		while x < dist and t < 400 do
			s = MoveMath.sprintStep(cfg, s, true, DT)
			x += s * DT
			t += DT
		end
		return t
	end
	local function leapRun(cfg: any, dist: number): number
		local m = cfg.mobility.leap
		local vx, vy = MoveMath.superLeapLaunch(cfg, 1, 0, 1, cfg.run.speed, 0)
		local air = 2 * vy / cfg.airGravity
		local cycle = math.max(m.charge + air, m.cooldown)
		return dist / (vx * air) * cycle
	end
	local function acroSprint(cfg: any): number
		local a = cfg.mobility.acrobat
		return a.run + (cfg.sprint.speed - cfg.run.speed) * (a.sprintGain or 1)
	end
	-- the Acrobat's crawl up a face with Boost held: scurry while the gate lets it, crawl and refill between
	local function crawlUp(cfg: any, height: number): (number, number)
		local a = cfg.mobility.acrobat
		local y, t, st, on, spent, idle = 0, 0, cfg.stamina.max, false, false, 99
		local least = st
		while y < height and t < 400 do
			if on and st <= 0 then
				spent = true
			end
			on = MoveMath.boostGate(cfg, st, on, spent)
			if on then
				st = math.max(0, st - a.crawlDrain * DT)
				idle = 0
			else
				st = MoveMath.staminaStep(cfg, st, false, false, DT, idle)
				idle += DT
			end
			least = math.min(least, st)
			y += (if on then a.crawlBurst else a.climb) * DT
			t += DT
		end
		return t, cfg.stamina.max - least
	end
	local swingAvg: { [string]: number } = {}
	local function swingSpeed(cfg: any, key: string): number?
		if swingAvg[key] then
			return swingAvg[key]
		end
		if not world then
			return nil
		end
		local sim = require("./swing_sim")
		local C = Config.City
		local d = C.districts.Downtown
		local pitch = C.downtown.block + C.downtown.street
		local boxes = {}
		for _, b in world.buildings do
			if b.district == "Downtown" then
				table.insert(boxes, b)
			end
		end
		local C2 = table.clone(Config)
		C2.Move = cfg
		local r = sim(C2, boxes, C.ground.y, { d.minX + 4 * pitch, 3, d.minZ + 40 }, { 0, 1 }, 12)
		local path = r.path
		local avg = (path[#path].z - path[1].z) / path[#path].t
		swingAvg[key] = avg
		return avg
	end

	test(
		"Polish pass 26: #0 the travel table (cross Downtown, the tallest roof, edge to edge, speed vs budget)",
		function()
			local C = Config.City
			local d = C.districts.Downtown
			local across = d.maxX - d.minX
			local tall = C.uptown.landmark.height
			local edge = C.mapSize
			print(
				string.format(
					"\n  pass 26 travel: Downtown %d across, the landmark %d up, the map %d edge to edge",
					across,
					tall,
					edge
				)
			)
			print("  pick     lvl  Downtown s (stam)   roof s (stam)   edge s   top legit / budget")
			for _, pick in M.mobilityOrder do
				for _, level in { 1, 15, 40 } do
					local cfg = cfgFor(pick, level)
					local cross, crossSt, roof, roofSt, edgeT = 0, 0, 0, 0, 0
					if pick == "flight" then
						cross, crossSt = flightRun(cfg, across, 0)
						roof, roofSt = flightRun(cfg, 0, tall)
						edgeT = flightRun(cfg, edge, 0)
					elseif pick == "speed" then
						cross, edgeT = speedRun(cfg, across), speedRun(cfg, edge)
						local m = cfg.mobility.speed
						roof, roofSt = tall / m.wallRun, tall / m.wallRun * m.wallDrain
					elseif pick == "leap" then
						cross, edgeT = leapRun(cfg, across), leapRun(cfg, edge)
						local c = cfg.mobility.leap.climb
						local per = ClimbMath.boundUp(cfg) / c.gravity + c.grip
						roof = math.ceil(tall / c.bound) * per
					elseif pick == "acrobat" then
						cross, edgeT = across / acroSprint(cfg), edge / acroSprint(cfg)
						roof, roofSt = crawlUp(cfg, tall)
					else
						local avg = swingSpeed(cfg, pick .. level) or cfg.mobility.swing.maxSpeed * 0.5
						cross, edgeT = across / avg, edge / avg
						local sw = cfg.mobility.swing
						local reach = SwingMath.range(cfg, level) * 0.8
						local left = tall
						while left > 0 do
							local h = math.min(reach, left)
							roof += SwingMath.zipPlan(cfg, 0, 0, 0, 0, h, 3) + 0.25
							left -= h
						end
						check(
							sw.zip <= MoveMath.speedCap(cfg, { swing = true }, false),
							"zips inside the cap"
						)
					end
					local cap = MoveMath.guardCap(cfg, { [pick] = true }, true, {}) * cfg.tolerance
					local top = 0
					for _, v in MoveRanks.speeds(cfg, pick) do
						top = math.max(top, v)
					end
					if pick == "flight" then
						top = math.max(top, cfg.flight.boost)
					end
					print(
						string.format(
							"  %-8s %3d  %6.1f (%3.0f)       %6.1f (%3.0f)  %6.1f   %5.0f / %5.0f",
							pick,
							level,
							cross,
							crossSt,
							roof,
							roofSt,
							edgeT,
							top,
							cap
						)
					)
					check(
						cross > 0 and cross < 60,
						string.format("%s %d crosses Downtown in %.1f s", pick, level, cross)
					)
					check(
						roof > 0 and roof < 40,
						string.format("%s %d climbs %d in %.1f s", pick, level, tall, roof)
					)
					check(roofSt <= cfg.stamina.max, pick .. " climbs the tallest roof inside one bar")
					check(
						top <= cap,
						string.format("%s %d: top legit %.0f inside the budget %.0f", pick, level, top, cap)
					)
				end
			end
		end
	)

	---------------------------------------------------------------------------
	-- the fixes
	---------------------------------------------------------------------------
	test(
		"Polish pass 26: #1 Super-speed sprints on touch with the stick at its edge (the smash still needs Boost)",
		function()
			check(ClimbMath.sprinting(M, false, true, 1), "the stick's edge sprints on touch")
			check(not ClimbMath.sprinting(M, false, false, 1), "not on a pad or a keyboard (Boost there)")
			check(has(MC, "local sprintHeld = ClimbMath.sprinting("), "Super-speed's sprint reads it")
			check(
				has(MC, "sprint = MoveMath.sprintStep(M, sprint, moving and sprintHeld, dt)"),
				"the ground sprint"
			)
			check(has(MC, "ClimbMath.speedSmash(M, boostHeld, sprint)"), "the smash keeps the real Boost")
			check(
				string.find(body(MC, 'elseif mode == "water" then'), "ClimbMath.sprinting(", 1, true) ~= nil
					or has(MC, 'InputController.isDown("Boost"),\n\t\t\t\tInputController.device == "touch"'),
				"the water run too"
			)
		end
	)

	test(
		"Polish pass 26: #2 #3 the camera's speed feel for every fast move, on the trained cruise",
		function()
			local F = Config.Fx.fov
			local R = Config.Cinema.camera.runFov
			check(R and R.from > M.sprint.speed and R.full > R.from, "past everyone's sprint")
			-- before: off a flight the view never widened (Super-speed at 100 and 125 had the walk's FOV)
			local k100, p100 = CinemaPlan.speedView(Config, "ground", 100, 100, 60, false, false, 1)
			local k125, p125 = CinemaPlan.speedView(Config, "ground", 125, 125, 60, false, false, 1)
			print(
				string.format(
					"  pass 26 camera: Super-speed 100: FOV 70 > %.1f, pull 0 > %.1f; 125: FOV 70 > %.1f, pull 0 > %.1f",
					F.base * k100,
					p100,
					F.base * k125,
					p125
				)
			)
			check(
				k100 > 1.1 and k125 > k100 and k125 <= 1 + R.fov + 1e-9,
				"a fast run widens, up to runFov.fov"
			)
			check(p100 > 1 and p125 <= R.pull + 1e-9, "and pulls back a little")
			local kw, pw = CinemaPlan.speedView(Config, "ground", 20, 20, 60, false, false, 1)
			check(kw == 1 and pw == 0, "a walk keeps the plain view")
			local ko, po = CinemaPlan.speedView(Config, "ground", 125, 125, 60, false, false, 0)
			check(ko == 1 and po == 0, "Camera motion Off: none")
			check(
				CinemaPlan.speedView(Config, "fly", 148, 148, 74, true, false, 1) == F.boost,
				"a boost keeps the boost FOV"
			)
			check(
				CinemaPlan.speedView(Config, "air", 30, 30, 60, false, false, 1) == F.leap,
				"a leap keeps the leap FOV"
			)
			-- a trained cruise (Jet Stream, 74) read against the base 60 as "faster than cruise"
			local r4 = MoveRanks.config(M, "flight", 4)
			local _, pullOld = CinemaPlan.speedView(Config, "fly", 74, 74, 60, false, false, 1)
			local _, pullNew = CinemaPlan.speedView(Config, "fly", 74, 74, r4.flight.cruise, false, false, 1)
			print(
				string.format(
					"  pass 26 camera: a trained cruise of 74 pulled back %.2f > %.2f studs",
					pullOld,
					pullNew
				)
			)
			check(pullOld > 0 and pullNew == 0, "a trained flier cruising is not 'fast'")
			check(has(CAM, "CinemaPlan.speedView("), "CameraController reads it")
			check(has(CAM, "MoveController.config().flight.cruise"), "on the hero's own cruise")
			check(not has(CAM, "Config.Move.flight.cruise"), "never the base cruise")
			check(
				has(CAM, "SWING.pull * swingK, viewPull"),
				"the pull-back shares the swing's ease and wall check"
			)
		end
	)

	test(
		"Polish pass 26: #4 a fall's drift never builds past a run (everyone's light air control)",
		function()
			local A = M.air
			check(A and A.accel > 0 and A.max >= M.run.speed and A.max <= M.caps.run, "inside the run's cap")
			for _, h in { 600, M.ceiling.hard } do
				local t = math.sqrt(2 * h / M.airGravity)
				local vx, vz = 0, 0
				local old = 0
				local x = 0
				while x < t do
					vx, vz = MoveMath.airSteer(vx, vz, 1, 0, A.accel, A.max, DT)
					old += 30 * DT
					x += DT
				end
				print(
					string.format(
						"  pass 26 drift: a %d-stud fall with the stick held: %.0f > %.0f studs/s",
						h,
						old,
						vx
					)
				)
				check(old > 90 and vx <= A.max + 1e-6, "capped (it was " .. math.floor(old) .. ")")
			end
			-- a leap's own speed is kept, only turned
			local vx, vz = MoveMath.airSteer(49, 0, 0, 1, A.accel, A.max, 1)
			check(math.abs(math.sqrt(vx * vx + vz * vz) - 49) < 1e-6, "a leap is never slowed")
			check(
				has(MC, "MoveMath.airSteer(vel.X, vel.Z, flat.X, flat.Z, A.accel, A.max, dt)"),
				"the device"
			)
			check(not has(MC, "vel += flat * 30 * dt"), "the old uncapped nudge is gone")
		end
	)

	test(
		"Polish pass 26: #5 #6 a Leap pressed while cooling down waits for it; a stun in the crouch stops it",
		function()
			check(M.leap.buffer > 0 and M.leap.buffer < M.leap.cooldown, "a short buffer")
			check(MoveMath.leapBuffered(M, 0.1, true), "held inside the buffer: pressed again")
			check(not MoveMath.leapBuffered(M, M.leap.buffer + 0.05, true), "too old")
			check(not MoveMath.leapBuffered(M, 0.1, false), "let go: dropped")
			-- a tapped everyone's leap lands before its cooldown is up (the press there was dropped)
			local _, vy = MoveMath.leapLaunch(M, 1, 0, 0)
			local land = M.leap.charge * M.leap.minCharge + 2 * vy / M.airGravity
			print(
				string.format(
					"  pass 26 leap: a tapped leap lands at %.2f s, its cooldown runs to %.2f s: a press there waited %.2f s (was dropped)",
					land,
					M.leap.cooldown,
					M.leap.cooldown - land
				)
			)
			check(
				land < M.leap.cooldown and M.leap.cooldown - land <= M.leap.buffer,
				"the buffer covers the gap"
			)
			check(has(MC, "fs.leapQueued = os.clock()"), "the press is kept")
			check(
				has(MC, 'feel.press("Leap")') and has(MC, "feel.press = onPressed"),
				"and pressed again when ready"
			)
			local launch = body(MC, "local function launch(frac: number)")
			check(
				string.find(launch, "if held() or downed() then", 1, true) ~= nil,
				"no leap out of a stun or Downed"
			)
		end
	)

	test(
		"Polish pass 26: #7 a Boost held at empty no longer flickers (the boost gate, also the scurry)",
		function()
			local St = M.stamina
			check(St.restart > St.boostMin and St.restart < St.max, "the restart mark")
			check(MoveMath.boostGate(M, St.boostMin, false, false), "a fresh press from boostMin")
			check(not MoveMath.boostGate(M, St.boostMin, false, true), "held after running dry: not yet")
			check(MoveMath.boostGate(M, St.restart, false, true), "until the restart mark")
			check(MoveMath.boostGate(M, 1, true, true), "on: while it lasts")
			-- 40 s of Boost held flying forward: the toggles before and after
			local function hold(new: boolean): (number, number)
				local vx, vy, vz = 0, 0, 0
				local st, on, spent, idle, flips, boosted = St.max, false, false, 99, 0, 0
				for _ = 1, math.floor(40 / DT) do
					if on and st <= 0 then
						spent = true
					end
					local want = if new
						then MoveMath.boostGate(M, st, on, spent)
						else (on or st >= St.boostMin)
					local b
					vx, vy, vz, b = MoveMath.flightStep(M, vx, vy, vz, 100, st, {
						wishX = 1,
						wishY = 0,
						wishZ = 0,
						vertical = 0,
						boost = want,
						omni = true,
						forward = 1,
					}, DT)
					if b ~= on then
						flips += 1
					end
					on = b
					boosted += if b then DT else 0
					st = MoveMath.staminaStep(M, st, false, b, DT, idle)
					idle = if b then 0 else idle + DT
				end
				return flips, boosted
			end
			local f0, b0 = hold(false)
			local f1, b1 = hold(true)
			print(
				string.format(
					"  pass 26 boost: 40 s of Boost held: %d on/off flips > %d, boosting %.1f > %.1f s",
					f0,
					f1,
					b0,
					b1
				)
			)
			check(f0 >= 20 and f1 <= f0 / 3, "the flicker is gone")
			check(b1 >= b0 * 0.85, "about the same boosting time")
			check(
				has(
					MC,
					"MoveMath.boostGate(M, MoveController.stamina, MoveController.boosting, fs.boostSpent)"
				),
				"flight"
			)
			check(
				has(MC, "MoveMath.boostGate(M, MoveController.stamina, fs.scurrying, fs.scurrySpent)"),
				"the scurry"
			)
			check(has(MC, "fs.boostSpent, fs.scurrySpent = false, false"), "a fresh press clears it")
		end
	)

	test(
		"Polish pass 26: #8 Super-speed's running jump keeps a buffed run, inside the buffed budget",
		function()
			local cfg = MoveRanks.config(M, "speed", 5)
			local m = cfg.mobility.speed
			local buffed = m.sprint * 1.25
			local ox = MoveMath.speedHop(cfg, buffed, 0, 1, 0, m.sprint)
			local nx, ny = MoveMath.speedHop(cfg, buffed, 0, 1, 0, m.sprint, buffed)
			print(
				string.format(
					"  pass 26 hop: a +25%% buffed run of %.0f hopped at %.0f > %.0f",
					buffed,
					ox,
					nx
				)
			)
			check(ox == m.sprint and math.abs(nx - buffed) < 1e-6, "the hop keeps the run")
			local cap = MoveMath.guardCap(cfg, { speed = true }, false, { speedBuff = 0.25 }) * cfg.tolerance
			check(math.sqrt(nx * nx + ny * ny) <= cap, "inside the server's buffed cap")
			local px = MoveMath.speedHop(cfg, 40, 0, 1, 0, 40, buffed)
			check(px == 40, "a slow run hops at its own speed")
			check(has(MC, "sprint, feel.hopTop())"), "both hops pass the top")
		end
	)

	test("Polish pass 26: #9 an Acrobat's wall run refills stamina like the air", function()
		local s = src(MC)
		local a = string.find(s, 'elseif mode == "wallrun" then', 1, true) or 0
		local b = string.find(s, 'elseif mode == "water" then', a, true) or 0
		local seg = string.sub(s, a, b)
		check(
			string.find(seg, "MoveMath.staminaStep(M, MoveController.stamina, false, false, dt", 1, true)
				~= nil,
			"it rests"
		)
	end)

	-- MoveGuard's per-sample sums for one Flight hero (the stamina mirror and the cap), as in MoveGuard's Heartbeat
	local function guardRun(new: boolean): number
		local cfg = MoveRanks.config(M, "flight", 5)
		local st = MoveCheck.new(0, 300, 0, 0)
		local mirror, device = 40, 40
		local boosting, want, drainAt = true, true, -math.huge
		local x, t, fails = 0, 0, 0
		local zeroUntil = 6 -- Weightless (Zero Point): 6 s
		while t < 14 do
			t += 0.1
			local zeroG = t < zeroUntil
			-- the device: free while zeroG, else it drains; it boosts at its own boost while it has stamina
			if not zeroG then
				device = math.max(0, device - cfg.stamina.boostDrain * 0.1)
			end
			local devBoost = device > 0
			x += (if devBoost then cfg.flight.boost else cfg.flight.cruise) * 0.1
			-- the server's mirror
			local free = new and zeroG
			local drain = boosting and not free
			mirror = MoveMath.staminaStep(cfg, mirror, true, drain, 0.1, t - drainAt)
			if drain then
				drainAt = t
			end
			if mirror <= 0 then
				boosting = false
			elseif new and not boosting and want and mirror >= cfg.stamina.boostMin then
				boosting = true
			end
			want = devBoost
			if not devBoost then
				boosting = false
			end
			local cap = MoveMath.guardCap(cfg, { flight = true }, boosting, { zeroG = zeroG })
			local ok = MoveCheck.sample(st, x, 300, 0, t, cap, cfg, S)
			if not ok then
				fails += 1
			end
		end
		return fails
	end

	test(
		"Polish pass 26: #10 #11 Weightless boosts free on the server too; the mirror follows a held boost",
		function()
			local before, after = guardRun(false), guardRun(true)
			print(
				string.format(
					"  pass 26 guard: a Flight hero (rank 5) boosting through Weightless on 40 stamina: %d failed samples > %d",
					before,
					after
				)
			)
			check(before > 0 and after == 0, "never pulled back")
			check(has(MG, 'or Status.has(hero.status, "zeroG", now)'), "MoveGuard: zeroG is free")
			check(
				has(MG, "t.wantBoost = on") and has(MG, "and t.wantBoost"),
				"the mirror takes a held boost back up"
			)
		end
	)

	test("Polish pass 26: #12 held travel buttons turn the camera by their drag on touch", function()
		local D = M.touch.dragTurn
		for _, a in { "Boost", "Leap", "Down", "Fly" } do
			check(D[a] == true, a .. " turns the camera")
		end
		check(D.Basic == nil, "the skill buttons keep their own aim drag")
		check(
			has(
				"src/client/Controllers/InputController.luau",
				"aim = aim or (turns ~= nil and turns[action] == true)"
			),
			"InputController.holdTouch reads it"
		)
	end)

	test("Polish pass 26: #13 tap-to-fly cruises at the spec's marker speed and clearance", function()
		local T2 = M.touch
		check(T2.markerFlySpeed > M.flight.cruise, "faster than a plain cruise")
		check(
			T2.markerFlySpeed <= MoveMath.speedCap(M, { flight = true }, false),
			"inside the server's flight cap without a boost"
		)
		check(has(MC, "target.Y + M.touch.markerClearance"), "the clearance from Config (was a literal 40)")
		check(has(MC, "feel.markerCfg(") and has(MC, "c.flight.cruise = v"), "the speed")
	end)

	test("Polish pass 26: #14 a dash or an arc mid-swing lets go of the line", function()
		local dash = body(MC, "function MoveController.dash(")
		local arc = body(MC, "function MoveController.arcTo(")
		check(string.find(dash, "feel.dropLine()", 1, true) ~= nil, "a dash")
		check(string.find(arc, "feel.dropLine()", 1, true) ~= nil, "a knock, a grapple, a launch")
	end)

	test(
		"Polish pass 26: #15-#17 the movement effects: water landings, phone cost, Reduce flashing",
		function()
			local g = body(MFX, "local function groundBelow(")
			check(string.find(g, "Enum.Material.Water", 1, true) ~= nil, "the ground says when it is water")
			check(has(MFX, "if fallSpeed >= F.crack.minFall and not wet then"), "no crack on the water")
			local _, n = string.gsub(src(MFX), "RaycastParams.new%(%)", "")
			check(n == 1, "one RaycastParams in MoveFx (" .. n .. ")")
			local _, nf = string.gsub(src("src/client/Fx/FeelFx.luau"), "RaycastParams.new%(%)", "")
			check(nf == 2, "FeelFx: its one shared and the dolphin's water ray (" .. nf .. ")")
			check(has(MFX, "if trail.Enabled ~= on then"), "the trail is written on a change")
			check(has(MFX, "if show or not linesHidden then"), "settled speed lines are left alone")
			check(has(MFX, "and not CameraController.reduceMotion"), "no pulsing lines under Reduce flashing")
		end
	)
end
