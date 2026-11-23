-- Surfing, carrying and the time trials (nate, 2026-11-23, Everything Left 879; Config.Move.feel.surf and .carry,
-- Config.Trials, Shared.RideMath, Shared.TrialMath, Shared.RideAnim). Checked here:
--   * the surf rules: who may surf, catching a roof, walking and gripping it, jumping and being thrown off, the lane
--     and roof checks the server makes, and the speed the server grants (it never pulls a surfer back)
--   * the carry rules: who may carry whom, every reason a carry ends, the leash over the carrier's trail, the carried
--     hero's speed walking through MoveCheck
--   * the trials: rings, runs (timing between samples), medals, the day's pay, bests, the board's score, the ghost's
--     text both ways, the save's clean, every course possible yet not too easy, every ring clear of the hub's boxes
--   * save v22, the poses (RideAnim in HeroAnim, MoveMode's range), the remotes and the wiring
-- Called from tests/run.luau: require("./ride_trials_test")({ test = test, check = check, Config = Config })
-- ONLY="Ride trials" runs just these.

local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local RideMath = require("../src/shared/RideMath")
	local TrialMath = require("../src/shared/TrialMath")
	local RideAnim = require("../src/shared/RideAnim")
	local HeroAnim = require("../src/shared/HeroAnim")
	local MoveMath = require("../src/shared/MoveMath")
	local MoveCheck = require("../src/shared/MoveCheck")
	local MoveRanks = require("../src/shared/MoveRanks")
	local Remotes = require("../src/shared/Remotes")
	local ProfileSchema = require("../src/shared/ProfileSchema")
	local WorldMap = require("../src/shared/WorldMap")
	local M = Config.Move
	local S = M.feel.surf
	local C = M.feel.carry
	local TR = Config.Trials

	local function has(path: string, needle: string): boolean
		return string.find(fs.readFile(path), needle, 1, true) ~= nil
	end

	-- the most a pick may move (its top rank, every style, boosting)
	local function topCap(pick: string): (number, any)
		local cfg = MoveRanks.config(M, pick, MoveRanks.max(M, pick))
		return MoveMath.guardCap(cfg, { [pick] = true }, true, {}), cfg
	end

	test("Ride trials: surf rules (pick, catch, roof walk, grip, jump and throw off)", function()
		check(RideMath.surfPick(S, "swing"), "the Swing pick surfs")
		check(not RideMath.surfPick(S, "flight") and not RideMath.surfPick(S, nil), "others do not")
		local hx, hz = S.car.size[1] / 2, S.car.size[2] / 2
		local roof = S.car.roof
		check(RideMath.catches(S, 0, roof + 1, 0, hx, hz, roof, 30), "feet just over the roof catch it")
		check(not RideMath.catches(S, 0, roof + S.catchAbove + 1, 0, hx, hz, roof, 30), "too high misses")
		check(
			not RideMath.catches(S, 0, roof - S.catchBelow - 0.5, 0, hx, hz, roof, 30),
			"below the roof misses"
		)
		check(not RideMath.catches(S, hx, roof, 0, hx, hz, roof, 30), "the very edge misses")
		check(not RideMath.catches(S, 0, roof, 0, hx, hz, roof, S.maxFall + 1), "falling too fast misses")
		local lx, lz = RideMath.clampRoof(S, 99, -99, hx, hz)
		check(
			math.abs(lx - (hx - S.inset)) < 1e-6 and math.abs(lz + (hz - S.inset)) < 1e-6,
			"kept on the roof"
		)
		local wx, wz = RideMath.walk(S, 0, 0, 1, 0, false, 0.1, hx, hz)
		check(math.abs(wx - S.walk * 0.1) < 1e-6 and wz == 0, "walks the roof at walk speed")
		local cx, cz = RideMath.walk(S, 0.5, 0.5, 1, 1, true, 0.1, hx, hz)
		check(cx == 0.5 and cz == 0.5, "crouched holds still")
		check(
			RideMath.holds(S, S.standGrip, false) and not RideMath.holds(S, S.standGrip + 1, false),
			"stand grip"
		)
		check(RideMath.holds(S, S.standGrip * 10, true), "crouched holds on through a hard brake")
		local vx, vy, vz = RideMath.jumpOff(S, 30, 0, 0, 0, 1)
		check(
			vx == 30 * S.jump.keep and vy == S.jump.up and vz == S.jump.add,
			"jump off keeps the car's speed"
		)
		local tx, ty = RideMath.throwOff(S, 40, -3, 0)
		check(tx == 40 and ty == S.throwUp, "thrown off with a pop up")
		-- the traffic is slower than the most a surfer is allowed (cruise x the flee pace)
		local L = Config.Life
		local cruise = L and L.traffic and L.traffic.cruise
		if cruise then
			check(cruise * 1.45 <= S.maxSpeed, "traffic (fleeing too) inside the surf cap")
		end
	end)

	test("Ride trials: the server's surf checks (lane, roof) and grant walk through MoveCheck", function()
		local lanes = { { ax = "x", c = 100, a0 = -200, a1 = 200, y = 0 } }
		check(RideMath.overLane(S, lanes, 0, 6, 100), "over the lane at roof height")
		check(not RideMath.overLane(S, lanes, 0, 6, 100 + S.lane + 8), "beside the road is not")
		check(not RideMath.overLane(S, lanes, 0, 60, 100), "high over it is not")
		check(not RideMath.overLane(S, lanes, 500, 6, 100), "past the lane's end is not")
		local hx, hz = 2.7, 5.1
		check(RideMath.overRoof(S, 0, 5, 0, hx, hz, 4.6, 20), "on the tram's roof")
		check(RideMath.overRoof(S, 0, 5, hz + S.slack + 20 * S.lagSpeed - 0.1, hx, hz, 4.6, 20), "lag slack")
		check(
			not RideMath.overRoof(S, 0, 5, hz + S.slack + 20 * S.lagSpeed + 1, hx, hz, 4.6, 20),
			"off the end"
		)
		-- a surfer at the most a vehicle goes, then the jump off, with the grant on: never a fail
		local St = Config.Safety
		for _, pick in S.picks do
			local base, cfg = topCap(pick)
			local cap = math.max(base, RideMath.grantCap(S))
			local st = MoveCheck.new(0, 0, 0, 0)
			local x, y, t, fails = 0, 0, 0, 0
			for _ = 1, 30 do
				t += 0.1
				x += S.maxSpeed * 0.1
				fails += if MoveCheck.sample(st, x, 0, 0, t, cap, cfg, St) then 0 else 1
			end
			for _ = 1, 10 do
				t += 0.1
				x += (S.maxSpeed * S.jump.keep + S.jump.add) * 0.1
				y += S.jump.up * 0.1
				fails += if MoveCheck.sample(st, x, y, 0, t, cap, cfg, St) then 0 else 1
			end
			check(fails == 0, pick .. ": riding and jumping off walk through MoveCheck with the grant")
		end
	end)

	test("Ride trials: carry rules (asks, drops, leash, speed)", function()
		local function ask(o: { [string]: any }): RideMath.CarryAsk
			local a = {
				flying = true,
				mates = true,
				dist = 4,
				carrierBusy = false,
				targetBusy = false,
				flagsMatch = true,
				downed = false,
				stunned = false,
				since = 99,
			}
			for k, v in o do
				(a :: any)[k] = v
			end
			return a
		end
		check(RideMath.canCarry(C, ask({})), "a flying squadmate close by may ask")
		local cases = {
			{ { mates = false }, "mate" },
			{ { flying = false }, "fly" },
			{ { downed = true }, "busy" },
			{ { targetBusy = true }, "busy" },
			{ { flagsMatch = false }, "flag" },
			{ { dist = C.reach + 1 }, "far" },
			{ { since = 0 }, "wait" },
		}
		for _, cs in cases do
			local ok, why = RideMath.canCarry(C, ask(cs[1]))
			check(not ok and why == cs[2], "refused: " .. cs[2])
		end
		check(RideMath.canCarry(C, ask({ dist = C.reach * 1.5 }), 2), "the answer allows slack")
		local function now(o: { [string]: any }): RideMath.CarryNow
			local n = {
				age = 1,
				mates = true,
				flagsMatch = true,
				carrierDown = false,
				carriedDown = false,
				stunned = false,
				moved = false,
				landed = 0,
				leash = true,
			}
			for k, v in o do
				(n :: any)[k] = v
			end
			return n
		end
		check(RideMath.dropWhy(C, now({})) == nil, "a carry goes on")
		local drops = {
			{ { carriedDown = true }, "downed" },
			{ { moved = true }, "moved" },
			{ { stunned = true }, "stun" },
			{ { mates = false }, "mate" },
			{ { flagsMatch = false }, "flag" },
			{ { age = C.maxTime }, "time" },
			{ { landed = C.landedFor }, "landed" },
			{ { leash = false }, "far" },
		}
		for _, d in drops do
			check(RideMath.dropWhy(C, now(d[1])) == d[2], "dropped: " .. d[2])
			check(C.lines[d[2]] ~= nil, "a line for " .. d[2])
		end
		for _, key in { "mate", "fly", "busy", "flag", "far", "wait" } do
			check(C.lines[key] ~= nil, "a refusal line for " .. key)
		end
		local trail = { { 0, 100, 0 }, { 10, 100, 0 } }
		check(RideMath.leashOk(C, trail, 10, 100 + C.hold[2], 0), "under the carrier's latest spot")
		check(RideMath.leashOk(C, trail, 0, 100 + C.hold[2], 0), "under an older spot (lag)")
		check(not RideMath.leashOk(C, trail, 60, 100, 0), "far from every spot")
		check(RideMath.rise(C, 0) == 0 and RideMath.rise(C, C.snap) == 1, "the rise eases in")
		-- the carried hero at the carrier's top speed walks through its own MoveCheck with the grant
		local St = Config.Safety
		local fly = topCap("flight")
		for _, pick in M.mobilityOrder do
			local base, cfg = topCap(pick)
			local cap = math.max(base, RideMath.carryCap(C, fly))
			local st = MoveCheck.new(0, 0, 0, 0)
			local x, y, t, fails = 0, 0, 0, 0
			for _ = 1, 30 do
				t += 0.1
				x += fly * 0.1 * 0.8
				y += fly * 0.1 * 0.6
				fails += if MoveCheck.sample(st, x, y, 0, t, cap, cfg, St) then 0 else 1
			end
			check(fails == 0, pick .. " hero carried at full flight speed walks through MoveCheck")
		end
	end)

	test("Ride trials: rings, runs, medals, pay, bests and the board", function()
		check(#TR.courses == #M.mobilityOrder, "one course a mobility pick")
		local seen = {}
		for i, c in TR.courses do
			check(TrialMath.index(TR, c.id) == i and TrialMath.course(TR, c.id) == c, c.id .. " found")
			check(M.mobility[c.pick] ~= nil, c.id .. "'s pick is real")
			check(not seen[c.pick], c.pick .. " has one course")
			seen[c.pick] = true
			check(TrialMath.forPick(TR, c.pick) == c, "forPick " .. c.pick)
			check(c.medals[1] < c.medals[2] and c.medals[2] < c.medals[3], c.id .. " medal times in order")
			check(c.medals[3] < TR.timeout, c.id .. " bronze inside the timeout")
			check(TrialMath.onPad(TR, c, c.pad[1] + 3, c.pad[2] + 3, c.pad[3]), "on " .. c.id .. "'s pad")
			check(not TrialMath.onPad(TR, c, c.pad[1] + TR.padRadius + 1, c.pad[2], c.pad[3]), "off the pad")
		end
		check(TrialMath.passes(0, 0, -10, 0, 0, 10, { 0, 0, 0, 2 }), "through the middle")
		check(not TrialMath.passes(0, 5, -10, 0, 5, 10, { 0, 0, 0, 2 }), "over it misses")
		local _, f = TrialMath.passes(0, 0, -10, 0, 0, 30, { 0, 0, 0, 2 })
		check(math.abs(f - 0.25) < 1e-6, "the crossing's fraction")

		-- a run flown straight through every ring's middle at 10 Hz: every ring in order, then the finish
		local c = TR.courses[1]
		local run = TrialMath.newRun(c.id, 0)
		local px, py, pz = c.pad[1], c.pad[2] + 3, c.pad[3]
		local t, speed = 0, 50
		local got, done = TrialMath.step(TR, run, px, py, pz, t)
		check(#got == 0 and not done, "the first sample only starts")
		local count, finished = 0, false
		for _, r in c.rings do
			local d = math.sqrt((r[1] - px) ^ 2 + (r[2] - py) ^ 2 + (r[3] - pz) ^ 2)
			local n = math.max(1, math.ceil(d / speed / 0.1))
			for k = 1, n do
				local a = k / n
				t += 0.1
				got, done = TrialMath.step(
					TR,
					run,
					px + (r[1] - px) * a,
					py + (r[2] - py) * a,
					pz + (r[3] - pz) * a,
					t
				)
				count += #got
				finished = finished or done
			end
			px, py, pz = r[1], r[2], r[3]
		end
		check(count == #c.rings and finished, "every ring passed and the run finished")
		check(run.finish ~= nil and run.finish <= t and run.finish > 0, "a finish time between samples")
		check(#run.passed == #c.rings and run.passed[1] <= run.passed[#run.passed], "ring times in order")
		local skip = TrialMath.newRun(c.id, 0)
		local r2 = c.rings[2]
		TrialMath.step(TR, skip, r2[1] + 60, r2[2], r2[3], 0) -- beside ring 2, nowhere near ring 1
		local g2 = TrialMath.step(TR, skip, r2[1], r2[2], r2[3], 1)
		check(#g2 == 0 and skip.next == 1, "a ring out of order does not count")
		check(
			#TrialMath.step(TR, TrialMath.newRun(c.id, 5), 0, 0, 0, 1) == 0,
			"a sample before GO is ignored"
		)

		check(TrialMath.medal(c, c.medals[1]) == 3 and TrialMath.medal(c, c.medals[2]) == 2, "gold, silver")
		check(
			TrialMath.medal(c, c.medals[3]) == 1 and TrialMath.medal(c, c.medals[3] + 1) == 0,
			"bronze, none"
		)
		local cr, paid = TrialMath.pay(TR, 1, 0, 0, 100)
		check(cr == TR.reward[1] and paid == 1, "bronze pays")
		cr = TrialMath.pay(TR, 1, paid, 100, 100)
		check(cr == 0, "the same medal again that day pays nothing")
		cr, paid = TrialMath.pay(TR, 3, 1, 100, 100)
		check(cr == TR.reward[3] - TR.reward[1] and paid == 3, "a better medal pays the difference")
		cr = TrialMath.pay(TR, 3, 3, 100, 101)
		check(cr == TR.reward[3], "the next day pays again")

		local tr = TrialMath.blank()
		local nb, nw = TrialMath.record(tr, c.id, 20000, 7)
		check(nb and nw and tr.best[c.id] == 20000, "the first time is a best")
		nb, nw = TrialMath.record(tr, c.id, 25000, 7)
		check(not nb and not nw, "a slower time is not")
		nb, nw = TrialMath.record(tr, c.id, 26000, 8)
		check(
			not nb and nw and tr.weekBest[c.id] == 26000 and tr.best[c.id] == 20000,
			"a new week starts again"
		)
		check(TrialMath.boardScore(TR, 20000) > TrialMath.boardScore(TR, 25000), "faster scores higher")
		check(TrialMath.boardMs(TR, TrialMath.boardScore(TR, 20000)) == 20000, "the board's score back to ms")
		check(TrialMath.boardId(TR, c.id) == TR.board.prefix .. c.id, "a board a course")
		check(TrialMath.clock(65.43) == "1:05.4", "the clock reads " .. TrialMath.clock(65.43))
	end)

	test(
		"Ride trials: every course possible for its pick, and no faster than its top speed allows",
		function()
			for _, c in TR.courses do
				local cap = topCap(c.pick)
				local best = TrialMath.minTime(TR, c, cap, M.tolerance)
				check(
					c.medals[1] >= best,
					string.format("%s gold %.1f s above the fastest %.1f s", c.id, c.medals[1], best)
				)
				check(TrialMath.plausible(TR, c, c.medals[1], cap, M.tolerance), c.id .. " gold is plausible")
				check(
					not TrialMath.plausible(TR, c, best * 0.5, cap, M.tolerance),
					c.id .. " half the fastest is not"
				)
				check(not TrialMath.plausible(TR, c, 0 / 0, cap, M.tolerance), "NaN is not")
				check(
					not TrialMath.plausible(TR, c, TR.timeout + 1, cap, M.tolerance),
					"past the timeout is not"
				)
				-- the first rank's base cap (no boost) still makes bronze
				local cfg0 = MoveRanks.config(M, c.pick, 0)
				local cap0 = MoveMath.guardCap(cfg0, { [c.pick] = true }, false, {})
				local length = TrialMath.pathLength(c)
				check(
					length / cap0 <= c.medals[3],
					string.format(
						"%s bronze %.0f s within reach at rank 0 (%.1f s straight)",
						c.id,
						c.medals[3],
						length / cap0
					)
				)
			end
		end
	)

	test("Ride trials: every ring and pad clear of the hub's boxes", function()
		local w = T.world or WorldMap.build(Config, 202647)
		local SKIP = { mark = true, glow = true }
		local function hits(x: number, y: number, z: number, r: number): string?
			for _, b in w.hubBoxes do
				if not SKIP[b.kind] and not b.ghost then
					local sx, sz = b.sx, b.sz
					if b.ry and (b.ry % 180) == 90 then
						sx, sz = sz, sx
					end
					local dx = math.max(0, math.abs(x - b.cx) - sx / 2)
					local dy = math.max(0, math.abs(y - b.cy) - b.sy / 2)
					local dz = math.max(0, math.abs(z - b.cz) - sz / 2)
					if dx * dx + dy * dy + dz * dz < r * r then
						return string.format("%s at %.0f,%.0f,%.0f", tostring(b.kind), b.cx, b.cy, b.cz)
					end
				end
			end
			return nil
		end
		for _, c in TR.courses do
			for i, r in c.rings do
				local h = hits(r[1], r[2], r[3], r[4])
				check(h == nil, string.format("%s ring %d clear (%s)", c.id, i, h or "ok"))
			end
			local h = hits(c.pad[1], c.pad[2] + 4, c.pad[3], 3)
			check(h == nil, string.format("%s pad clear (%s)", c.id, h or "ok"))
		end
	end)

	test("Ride trials: the ghost's text both ways, the save (v22) and its clean", function()
		local samples = {}
		for i = 0, 99 do
			table.insert(samples, -330 + i * 1.37)
			table.insert(samples, 0.2 + math.sin(i / 7) * 40)
			table.insert(samples, 70 - i * 2.11)
		end
		local text = TrialMath.encode(TR, samples, TR.ghost.rate)
		check(string.match(text, "^[A-Za-z0-9_%-]+$") ~= nil, "the ghost is plain letters")
		check(#text < #samples * 3, string.format("compressed (%d letters for %d numbers)", #text, #samples))
		local back, rate = TrialMath.decode(TR, text)
		check(back ~= nil and rate == TR.ghost.rate and #(back :: any) == #samples, "decodes to every sample")
		local worst = 0
		for i, v in back or {} do
			worst = math.max(worst, math.abs(v - samples[i]))
		end
		check(worst <= TR.ghost.quant / 2 + 1e-6, string.format("within half a quantum (%.3f)", worst))
		check(TrialMath.decode(TR, "!!!!!!!!!!!!!!") == nil, "bad text decodes to nothing")
		check(TrialMath.decode(TR, string.sub(text, 1, 5)) == nil, "short text decodes to nothing")
		local gx = TrialMath.ghostAt(back :: any, rate, 0.05)
		check(
			gx ~= nil and math.abs((gx :: number) - (samples[1] + samples[4]) / 2) < 0.3,
			"eased between samples"
		)
		check(TrialMath.ghostAt(back :: any, rate, 100) == nil, "gone past its end")

		local p = ProfileSchema.default()
		check(ProfileSchema.VERSION >= 22 and type(p.trials) == "table", "v22 has trials")
		local old = ProfileSchema.default()
		old.version = 21
		old.trials = nil
		local up = ProfileSchema.load(old)
		check(type(up.trials) == "table" and next(up.trials.best) == nil, "a v21 save gets empty trials")
		local bad = ProfileSchema.default()
		bad.trials = {
			best = { flight = 12345, speed = -4, nope = 9, leap = 0 / 0 },
			weekBest = { swing = 1e12 },
			ghost = { flight = text, speed = "<script>", leap = 5 },
			paid = { flight = 9, acrobat = 2 },
			paidDay = { acrobat = 20000 },
			week = "x",
		}
		local fixed = ProfileSchema.load(bad)
		local tr = fixed.trials
		check(tr.best.flight == 12345 and tr.best.speed == nil and tr.best.nope == nil, "bad bests dropped")
		check(tr.best.leap == nil and tr.weekBest.swing == nil, "NaN and huge times dropped")
		check(
			tr.ghost.flight == text and tr.ghost.speed == nil and tr.ghost.leap == nil,
			"only real ghosts kept"
		)
		check(
			tr.paid.flight == nil and tr.paid.acrobat == 2 and tr.paidDay.acrobat == 20000,
			"pay kept in range"
		)
		check(tr.week == 0, "a bad week is 0")
		local view = ProfileSchema.clientView(fixed)
		check(view.trialBest ~= nil and view.trialBest.flight == 12345, "the client sees its bests")
		check(view.trials == nil, "but not the ghosts or pay")
	end)

	test("Ride trials: poses, remotes and wiring", function()
		for i, m in RideAnim.MODES do
			check(HeroAnim.modeIndex[m] == 29 + i, m .. " appended in order (after the feel moves)")
			check(RideAnim.CLIPS[m] ~= nil and HeroAnim.CLIPS[m] ~= nil, m .. " has a clip")
		end
		check(Remotes.MoveMode.schema[1].max == #HeroAnim.MODES, "MoveMode takes every mode index")
		for _, id in
			{
				"SurfOn",
				"SurfOff",
				"CarryAsk",
				"CarryAnswer",
				"CarryDrop",
				"TrialStart",
				"TrialQuit",
				"TrialBoard",
			}
		do
			check(
				Remotes[id] ~= nil and Remotes[id].dir == "C2S" and Remotes[id].rate ~= nil,
				id .. " is a rated C2S"
			)
		end
		for _, id in { "CarryAsked", "RideNote", "TrialState", "TrialBoardData" } do
			check(Remotes[id] ~= nil and Remotes[id].dir == "S2C", id .. " is S2C")
		end
		check(Remotes.TrialStart.schema[1].max >= #TR.courses, "TrialStart takes every course")
		for _, row in
			{
				"surfLand",
				"surfJump",
				"carryLift",
				"carryDrop",
				"trialCount",
				"trialGo",
				"trialGate",
				"trialFinish",
				"trialRecord",
			}
		do
			check(Config.Audio.sounds[row] ~= nil, "a sound row " .. row)
		end
		check(Config.Ui.popups.cards.carryAsk ~= nil, "the carry card is a popup")
		check(
			has("src/server/init.server.luau", "RideService")
				and has("src/server/init.server.luau", "TrialService"),
			"server boots them"
		)
		check(
			has("src/client/init.client.luau", "RideClient.init()")
				and has("src/client/init.client.luau", "TrialClient.init()"),
			"client inits them"
		)
		check(
			has("src/server/Services/MoveGuard.luau", "function MoveGuard.allow"),
			"MoveGuard grants carried speed"
		)
		check(has("src/server/Services/SetPieceMeshes.luau", "surf.tag"), "driven rigs are surfable")
		check(has("src/server/Services/IncidentService.luau", "surf.tag"), "the runaway tram is surfable")
		check(has("src/client/Controllers/TrialClient.luau", "PLACEHOLDER ART"), "the trial art is labelled")
	end)
end
