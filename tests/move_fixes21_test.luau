-- Movement fixes (nate's playtest 2026-11-21 02:36Z, 02:46Z and 03:03Z): carried props swing, the Phase Rush for
-- flight, Weightless floats robots, omnidirectional moves (dashes, launches and rides follow the stick; flying back
-- leans back), a long Shrink, walls that hold when grabbed or glided into, the Swing's wall crawl, a Yank that
-- lands, higher Hulk-climb bounds, and two-handed weapon arms that never twist. Called from tests/run.luau:
--   require("./move_fixes21_test")({ test = test, check = check, Config = Config })
-- ONLY="Move fixes 21" runs just these.

local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local M = Config.Move
	local MV = M.moves
	local MoveMath = require("../src/shared/MoveMath")
	local MoveCheck = require("../src/shared/MoveCheck")
	local MoveRanks = require("../src/shared/MoveRanks")
	local MoveActs = require("../src/shared/MoveActs")
	local ThrowMath = require("../src/shared/ThrowMath")
	local ClimbMath = require("../src/shared/ClimbMath")
	local AbilityRules = require("../src/shared/AbilityRules")
	local HeroAnim = require("../src/shared/HeroAnim")
	local AnimIK = require("../src/shared/AnimIK")

	local function src(path: string): string
		return fs.readFile(path)
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end
	local function near(a: number, b: number, tol: number?): boolean
		return math.abs(a - b) <= (tol or 1e-3)
	end
	local MC = "src/client/Controllers/MoveController.luau"

	-- a straight run through MoveCheck at 10 Hz: `speed` for `time` s, then `burst` studs in `burstTime` s
	-- (granted `grant` studs at the burst's start); how many samples it pulls back
	local function run(
		cap: number,
		speed: number,
		time: number,
		burst: number,
		burstTime: number,
		grant: number?
	)
		local st = MoveCheck.new(0, 50, 0, 0)
		local fails, x, t = 0, 0, 0
		while t < time - 1e-6 do
			t += 0.1
			x += speed * 0.1
			local ok, _, wait = MoveCheck.sample(st, x, 50, 0, t, cap, M, Config.Safety)
			if not ok and not wait then
				fails += 1
			end
		end
		if grant then
			MoveCheck.grant(st, grant, t)
		end
		local x0, t0 = x, t
		while t < t0 + burstTime + 0.3 - 1e-6 do
			t += 0.1
			x = x0 + burst * math.min(1, (t - t0) / burstTime) + speed * math.max(0, t - t0 - burstTime)
			local ok, _, wait = MoveCheck.sample(st, x, 50, 0, t, cap, M, Config.Safety)
			if not ok and not wait then
				fails += 1
			end
		end
		return fails
	end

	test("Move fixes 21: carried props swing like wrecks and robots, then throw (a)", function()
		local TT = Config.Throw
		check(TT.swing.props == true, "props swing (Config.Throw.swing.props)")
		local n = 0
		for kind in TT.kinds do
			check(ThrowMath.swingable(TT, kind), kind .. " swings while carried")
			n += 1
		end
		check(n >= 8, "every throwable kind checked (" .. n .. ")")
		check(
			not ThrowMath.swingable(TT, nil) and not ThrowMath.swingable(TT, "nope"),
			"nothing held: no swing"
		)
		check(
			has("src/client/Controllers/ThrowClient.luau", "if swingable() then")
				and has("src/server/Services/ThrowService.luau", "if not ThrowMath.swingable(T, kind) then"),
			"the device and the server read the same rule"
		)
		check(has(MC, "MoveController.scales.carry ~= nil"), "carrying, Fly never spends a Yank (it swings)")
	end)

	test("Move fixes 21: the Phase Rush is a steered ghost rush ending in a shockwave (b)", function()
		local R = MV.phase.rush
		check(R ~= nil and R.range >= 50 and R.time <= 0.5, "a long, fast rush")
		check(R.shock.radius >= 14 and R.shock.coeff > 0 and R.shock.knock > 0, "a shockwave where it ends")
		check(R.cooldown >= 3 and R.stamina > 0 and R.tap > 0, "a cooldown, a stamina cost and a double tap")
		local cfg = MoveRanks.config(M, "flight", 5)
		local cap = MoveMath.guardCap(cfg, { flight = true }, true, {})
		check(R.range / R.time > cap, "faster than the flight cap: a granted distance")
		check(
			run(cap, cfg.flight.boost, 2, R.range, R.time, R.range + 10) == 0,
			"granted, MoveCheck never pulls back"
		)
		local ms = "src/server/Services/MoveActService.luau"
		check(
			has(ms, "local function phaseRush(")
				and has(ms, "MoveGuard.grant(hero, dir.Magnitude + 10)")
				and has(ms, 'HeroService.buff(hero, "resist", 1, time + 0.15)'),
			"the server grants it, keeps the hero unhurt and hits on the way and at the end"
		)
		check(has(ms, "dir.Magnitude > R.range + 1"), "never further than its range")
		check(
			has(MC, "phaseRush(now)") and has(MC, 'MoveController.act("phase", pos, dir * range, nil, 0, 2)'),
			"a double tap of Boost in flight sets it off"
		)
		check(has(MC, "MoveController.dash(dir, range, time, true)"), "and it steers (an omni dash)")
		check(
			has("src/client/Controllers/MoveActClient.luau", 'id == "phase" and extra == 2'),
			"others see it"
		)
		check(
			string.find(MoveActs.howTo(M, "phase", "mouse"), "Shift twice", 1, true) ~= nil,
			"the card says how: " .. MoveActs.howTo(M, "phase", "mouse")
		)
		check(MV.phase.time > 0 and MV.phase.exit ~= nil, "the boost-into-a-building flicker stays")
	end)

	test("Move fixes 21: Weightless also floats the robots round the hero (c)", function()
		local row = Config.Abilities.list.Weightless
		check(row.zeroG == true, "it still lets anyone fly")
		check(
			row.floatFoes and row.floatFoes >= 2 and (row.radius or 0) >= 15,
			"robots within its radius float"
		)
		local cs = "src/server/Services/CombatService.luau"
		check(
			has(cs, 'CombatService.moveHit(hero, pos, eff.radius or 20, 0, "float", eff.floatFoes)'),
			"as the float status (lifted, no attacks)"
		)
		check(has("src/client/Ui/LoadoutScreen.luau", "robots float"), "its card says so")
	end)

	test("Move fixes 21: dashes, launches and rides follow the stick; flying back leans back (d)", function()
		local O = M.omni.moves
		-- the aim forward and a little down; the camera faces -z
		local ax, ay, az = 0, -0.2, -1
		local x, y, z = MoveMath.travelDir(M, ax, ay, az, 0, -1)
		check(z < -0.9 and y < 0, "the stick forward keeps the aim (and its pitch)")
		x, y, z = MoveMath.travelDir(M, ax, ay, az, 1, 0)
		check(near(x, 1) and near(y, 0) and near(z, 0), "the stick right dashes right (a strafe)")
		x, y, z = MoveMath.travelDir(M, ax, ay, az, 0, 1)
		check(near(z, 1) and near(x, 0), "the stick back dashes back")
		x, y, z = MoveMath.travelDir(M, ax, ay, az, 0.1, 0)
		check(z < -0.9, "a stick barely pushed keeps the aim")
		local fwd = math.cos(math.rad(O.keep * 0.5))
		x, _, z = MoveMath.travelDir(M, ax, ay, az, math.sin(math.rad(O.keep * 0.5)), -fwd)
		check(z < -0.9, "a stick near forward keeps the aim (and the lock)")
		-- a dash steers at its turn rate, never faster or slower
		local vx, vz = MoveMath.dashSteer(M, 0, -100, 1, 0, 0.1)
		check(near(math.sqrt(vx * vx + vz * vz), 100), "a steered dash keeps its speed")
		local turned = math.deg(math.atan2(vx, -vz))
		check(near(turned, O.turn * 0.1, 0.5), string.format("and turns %.1f degrees in 0.1 s", turned))
		vx, vz = MoveMath.dashSteer(M, 0, -100, 0, 0, 0.1)
		check(vx == 0 and vz == -100, "no stick: straight on")
		-- a steered 30-stud dash is the same distance: the same grant covers it
		local cap = MoveMath.guardCap(M, {}, false, {})
		check(run(cap, M.run.speed, 1, 30, 0.18, 36) == 0, "a granted dash passes MoveCheck")
		-- facing: back and sideways face the camera; straight along the look faces the travel
		check(MoveMath.facesCamera(M, 0, 60, 0, -1), "backwards faces the camera")
		check(MoveMath.facesCamera(M, 60, 0, 0, -1), "sideways faces the camera")
		check(not MoveMath.facesCamera(M, 0, -110, 0, -1), "a boost along the look faces its travel")
		check(MoveMath.facesCamera(M, 0, 0, 0, -1), "a hover faces the camera")
		check(
			has(MC, 'or (((mode == "dash" and arc == nil) or mode == "ride") and camWay)'),
			"the device uses it"
		)
		-- the pose: backwards flight leans back (flyBack), a boost backwards too; forward stays the flight pose
		check(HeroAnim.CLIPS.flyBack ~= nil, "the flyBack clip")
		check(HeroAnim.modeClip("fly", 60, false, nil, { back = 1 }) == "flyBack", "flying back leans back")
		check(HeroAnim.modeClip("fly", 110, false, nil, { back = 0.9 }) == "flyBack", "a backwards boost too")
		check(HeroAnim.modeClip("fly", 60, false, nil, { back = 0 }) == "fly", "forward is the flight pose")
		check(HeroAnim.modeClip("fly", 110, false, nil, { back = 0 }) == "flyFast", "a boost forward")
		check(HeroAnim.modeClip("fly", 5, false, nil, { back = 1 }) == "hover", "slow is a hover")
		check(
			has("src/client/Controllers/HeroAnimator.luau", "back = back,"),
			"every device reads the back share"
		)
		-- travel powers send the stick's way to the server; rides steer faster
		local cc = "src/client/Controllers/CombatClient.luau"
		check(has(cc, "MoveMath.travelDir(Config.Move"), "the cast's direction follows the stick")
		check(
			has(cc, "MoveController.dash(dir, d, eff.time or 0.18, eff.travel == true)"),
			"a travel dash steers"
		)
		check(has(MC, "dt * M.omni.moves.ride") and has(MC, "dt * M.omni.moves.rail"), "rides steer harder")
		check(O.ride > 4 and O.rail > 1.2, "faster than before (air 4, surf 5, rail 1.2)")
	end)

	test("Move fixes 21: Shrink lasts and is balanced by its cooldown (e)", function()
		local row = Config.Abilities.list.ShrinkDodge
		check(row.formDur >= 20, "tiny for " .. row.formDur .. " s")
		check(row.cd > row.formDur, "the cooldown outlasts it (" .. row.cd .. " s)")
		check(row.duration <= 1.5 and row.value == 1, "the full dodge stays a short window")
		check(row.extra[1][2] <= 0.3, "a smaller run bonus for the long form")
		local long = AbilityRules.effective(Config, "ShrinkDodge", 3, 1)
		check(long.formDur > row.formDur, "Long Shrink makes it longer still")
		local cs = "src/server/Services/CombatService.luau"
		check(
			has(cs, "local formDur = eff.formDur or eff.duration")
				and has(cs, "HeroService.setForm(hero, eff.form, eff.scale or 1, formDur)"),
			"the form and its extras run for formDur"
		)
	end)

	test("Move fixes 21: grabbing or gliding into a wall no longer breaks it (f)", function()
		local full = { MoveMath.superLeapLaunch(M, 1, 0, 1, M.caps.run, 0) }
		local most = { MoveMath.superLeapLaunch(M, 1, 0, 0.7, M.caps.run, 0) }
		local tap = { MoveMath.superLeapLaunch(M, 1, 0, 0) }
		check(ClimbMath.leapSmash(M, full[1], full[3], -1, 0), "a full charged running leap still smashes")
		check(not ClimbMath.leapSmash(M, most[1], most[3], -1, 0), "a 70% running leap grabs the wall")
		check(not ClimbMath.leapSmash(M, tap[1], tap[3], -1, 0), "a tapped leap grabs the wall")
		check(ClimbMath.leapSmash(M, most[1], most[3], -1, 0, true), "holding Boost smashes on purpose")
		check(M.mobility.leap.smash.fast > M.mobility.leap.smash.into, "the no-Boost bar is higher")
		check(M.mobility.leap.climb.bite.plain == 0, "a plain grab bites no structure damage")
		check(has("src/server/Services/ImpactService.luau", "mult = B.plain or 1"), "the server holds to it")
		check(MV.wallCrusher.bite > 1, "Wall Crusher's grabs still bite")
		local mc = src(MC)
		check(
			string.find(
				mc,
				"local RAM_MODES = { fly = true, dash = true, pound = true, ride = true }",
				1,
				true
			) ~= nil,
			"a glide is no ram"
		)
	end)

	test("Move fixes 21: the Swing crawls on walls (g)", function()
		check(MoveMath.crawlGrab(0, -1, 0, 0, 1), "the stick into a wall: stick to it")
		check(MoveMath.crawlGrab(0.5, -0.8, 0, 0, 1), "half-on still grabs")
		check(not MoveMath.crawlGrab(1, 0, 0, 0, 1), "running along it: no")
		check(not MoveMath.crawlGrab(0, 1, 0, 0, 1), "pulling away: no")
		check(not MoveMath.crawlGrab(0, -1, 0, 1, 0), "a floor is stood on")
		check(not MoveMath.crawlGrab(0, 0, 0, 0, 1), "no stick: no grab")
		check(
			has(MC, '(pick == "acrobat" or pick == "swing") and moving')
				and has(MC, 'if pick == "swing" and not held() then')
				and has(MC, "MoveMath.crawlGrab(flat.X, flat.Z, bump.Normal.X, bump.Normal.Y, bump.Normal.Z)"),
			"walked, jumped or swung into a wall, the Swing crawls"
		)
		local cap = MoveMath.speedCap(MoveRanks.config(M, "swing", 0), { swing = true }, false)
		local a = MoveRanks.config(M, "acrobat", 5).mobility.acrobat
		check(a.crawlBurst <= cap and a.cap <= cap, "the crawl and its jump stay inside the Swing cap")
	end)

	test("Move fixes 21: Yank aims from the camera and always lands in the hands (h)", function()
		local y = MV.yank
		check(y.cone >= 24 and y.airCone > 0 and y.airCone < y.cone, "a wider cone; a tight one in the air")
		-- the camera 12 behind and 4 above the body, looking at a robot 40 ahead of the body
		local eye = { 0, 14, 12 }
		local robot = { id = 7, x = 0, y = 10, z = -40 }
		local lx, ly, lz = 0, (10 - 14), -52
		local l = math.sqrt(lx * lx + ly * ly + lz * lz)
		local cfg = { range = y.range + 12.6, cone = y.cone }
		local c = MoveActs.aimPick(cfg, eye[1], eye[2], eye[3], lx / l, ly / l, lz / l, { robot })
		check(c ~= nil and c.id == 7, "the robot under the crosshair is picked")
		local off = MoveActs.aimPick(cfg, eye[1], eye[2], eye[3], 1, 0, 0, { robot })
		check(off == nil, "one far off the aim is not")
		check(
			has("src/client/Controllers/MoveActClient.luau", "local e = eye or from"),
			"the device aims from the eye"
		)
		check(has(MC, "if yank(air) then"), "it works in the air too")
		local ts = "src/server/Services/ThrowService.luau"
		check(
			has(ts, "EnemyService.place(id, r.Position + r.CFrame.LookVector * 3)")
				and has(ts, "if yanked then Config.Move.moves.yank.range + 12"),
			"a snagged pull is brought in and held"
		)
	end)

	test("Move fixes 21: the Hulk climb's bounds go higher (i)", function()
		local C = M.mobility.leap.climb
		check(C.bound >= 45, "a bound rises " .. C.bound .. " studs (was 30)")
		local r5 = MoveRanks.config(M, "leap", 5).mobility.leap.climb
		check(r5.bound > C.bound, "Skybound higher still (" .. r5.bound .. ")")
		for _, rank in { 0, 5 } do
			local cfg = MoveRanks.config(M, "leap", rank)
			check(
				ClimbMath.boundUp(cfg) <= MoveMath.speedCap(cfg, { leap = true }, false),
				"rank " .. rank .. ": a bound stays inside the Leaping cap"
			)
		end
	end)

	test("Move fixes 21: two-handed arms never twist (the wrists and the roll stay in limits)", function()
		local n, worstW, worstL, worstTw, worstBend = 0, 0, 0, 0, 0
		for name, clip in HeroAnim.CLIPS do
			local isTwo = string.find(name, "@", 1, true) ~= nil
				or table.find(HeroAnim.ROBOT_SWINGS, name) ~= nil
			if isTwo then
				n += 1
				local steps = math.max(8, math.floor(clip.dur * 60))
				for i = 0, steps do
					local a = HeroAnim.sample(name, clip.dur * i / steps)
					local rw = AnimIK.turn(AnimIK.angles(a.RightWrist))
					local lw = AnimIK.turn(AnimIK.angles(a.LeftWrist))
					worstW = math.max(worstW, rw)
					worstL = math.max(worstL, lw)
					local e = a.RightElbow or { 0, 0, 0 }
					worstTw = math.max(worstTw, math.abs(e[2]))
					worstBend = math.max(worstBend, math.abs(e[1]), math.abs((a.LeftElbow or { 0 })[1]))
				end
			end
		end
		check(n >= 50, "two-handed clips checked (" .. n .. ")")
		check(worstW <= AnimIK.BEND + 1, string.format("the right wrist bends at most %.0f degrees", worstW))
		check(worstL <= 1, string.format("the left wrist stays straight (%.1f)", worstL))
		check(worstTw <= AnimIK.TWIST + 1, string.format("the forearm rolls at most %.0f degrees", worstTw))
		check(worstBend <= 151, string.format("elbows bend at most %.0f degrees", worstBend))
		-- the split: a pure roll of the forearm goes into the elbow, a bend stays in the wrist
		local arm = AnimIK.arm(Config.HeroRig)
		local el, wr = AnimIK.split(arm, "R", { 40, 0, 0 }, AnimIK.angles({ 0, 60, 0 }))
		check(near(el[2], 60, 0.5) and AnimIK.turn(AnimIK.angles(wr)) < 0.5, "a roll moves into the elbow")
		el, wr = AnimIK.split(arm, "R", { 40, 0, 0 }, AnimIK.angles({ 50, 0, 0 }))
		check(
			near(el[2], 0, 0.5) and near(AnimIK.turn(AnimIK.angles(wr)), 50, 0.5),
			"a bend stays at the wrist"
		)
		local big = AnimIK.clampTurn(AnimIK.angles({ 170, 0, 0 }), AnimIK.BEND)
		check(near(AnimIK.turn(big), AnimIK.BEND, 0.01), "a turn is held to its most")
		check(typeof(HeroAnim.warm) == "function", "a device builds the copies a frame at a time")
		check(
			has("src/client/Controllers/HeroAnimator.luau", "HeroAnim.warm()"),
			"HeroAnimator warms them after load"
		)
	end)
end
