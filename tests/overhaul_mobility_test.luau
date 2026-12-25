-- The mobility rework (nate, 2026-12-25; notes/Duet Overhaul Doc.md 3G): "Swinging doesn't make you go high enough or
-- fast enough", "the line needs to grab the air sometimes", "I think they could all be polished". The travel momentum
-- (Shared.Momentum), the new swing (Shared.SwingMath), each pick's own long-distance trick, the server's speed check
-- over all of it, the touch steering help and the city's reactions, through the bots in tests/travel_sim.luau. Called
-- from tests/run.luau; ONLY="Overhaul mobility" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local Momentum = require("../src/shared/Momentum")
	local MoveMath = require("../src/shared/MoveMath")
	local MoveCheck = require("../src/shared/MoveCheck")
	local MoveRanks = require("../src/shared/MoveRanks")
	local SwingMath = require("../src/shared/SwingMath")
	local SteerHelp = require("../src/shared/SteerHelp")
	local PassReact = require("../src/shared/PassReact")
	local DuelMoves = require("../src/shared/DuelMoves")
	local sim = require("./travel_sim")
	local M = Config.Move
	local S = Config.Safety
	local len3 = MoveMath.len3
	local PICKS = M.mobilityOrder

	local function has(path: string, needle: string): boolean
		return string.find(fs.readFile(path), needle, 1, true) ~= nil
	end

	-- a street of towers 6,300 studs long (both sides, 120 to 380 tall), and open ground
	local towers = {}
	for i = 0, 70 do
		for _, s in { -1, 1 } do
			table.insert(towers, {
				x = s * 62,
				z = i * 90,
				sx = 70,
				sz = 72,
				base = 0,
				top = 120 + (i * 37 + (s + 1) * 60) % 260,
			})
		end
	end
	local ROUTES = { { "open ground", {} }, { "a street of towers", towers } }
	local ROUTE = 6000
	-- a decent swinger: most releases well timed, one early, one late, a line pull every third swing
	local DECENT = { 0.5, 0.3, 0.6, 0.55, 0.8 }
	local EXPERT = { 0.55 }

	local memo: { [string]: any } = {}
	local function cross(pick: string, rank: number, route: number, o: any?): any
		local x = o or {}
		local key = table.concat({ pick, rank, route, x.name or "" }, "|")
		if not memo[key] then
			memo[key] = sim(Config, {
				pick = pick,
				rank = rank,
				boxes = ROUTES[route][2],
				start = { 0, 3, 0 },
				goal = ROUTE,
				skill = x.skill or DECENT,
				pull = x.pull or 3,
				dive = x.dive,
				look = x.look,
			})
		end
		return memo[key]
	end

	-- the path through the server's check at 10 Hz, as MoveGuard does it: the travel caps open out of a fight and close
	-- behind it (Momentum.guardStep). fightAt: when the server sees a fight start (nil: never); bursty: samples late in
	-- pairs. Returns the pull-backs and the strikes.
	local function guard(
		pick: string,
		rank: number,
		path: { any },
		fightAt: number?,
		bursty: boolean?
	): (number, number)
		local base = MoveRanks.config(M, pick, rank)
		local g = Momentum.newGuard()
		local st = MoveCheck.new(path[1].x, path[1].y, path[1].z, 0)
		local fails, strikes, nextT, last = 0, 0, 0.1, 0
		for _, p in path do
			if p.t >= nextT then
				nextT += 0.1
				local at = p.t
				if bursty and math.floor(p.t * 10 + 0.5) % 2 == 1 then
					at += 0.08
				end
				local open = Momentum.guardStep(base, g, fightAt ~= nil and p.t >= fightAt, p.t - last)
				last = p.t
				local cfg = Momentum.config(base, pick, math.ceil(open * base.momentum.steps - 1e-6))
				local cap = MoveMath.guardCap(cfg, { [pick] = true }, true, {})
				local ok, strike, wait = MoveCheck.sample(st, p.x, p.y, p.z, at, cap, cfg, S)
				if not ok and not wait then
					fails += 1
				end
				if strike then
					strikes += 1
				end
			end
		end
		return fails, strikes
	end

	test("Overhaul mobility: every pick crosses the city in about the same time", function()
		for _, rank in { 0, 3, 5 } do
			for r, route in ROUTES do
				local slow, fast = 0, math.huge
				local line = {}
				for _, pick in PICKS do
					local x = cross(pick, rank, r)
					check(x.time ~= nil, string.format("%s rank %d crosses %s", pick, rank, route[1]))
					local t = x.time or 999
					slow, fast = math.max(slow, t), math.min(fast, t)
					table.insert(line, string.format("%s %.1f", pick, t))
				end
				print(
					string.format(
						"  mobility rework: %d studs over %s, rank %d: %s s (spread %.0f%%)",
						ROUTE,
						route[1],
						rank,
						table.concat(line, ", "),
						(slow / fast - 1) * 100
					)
				)
				check(
					slow / fast <= 1.12,
					string.format("rank %d, %s: %.1f to %.1f s, within 12%%", rank, route[1], fast, slow)
				)
			end
		end
	end)

	test("Overhaul mobility: a decent swinger races a flyer, a good one can win", function()
		for _, rank in { 0, 5 } do
			for r, route in ROUTES do
				local flyer = cross("flight", rank, r).time
				local decent = cross("swing", rank, r).time
				check(
					decent <= flyer * 1.1,
					string.format("rank %d, %s: %.1f s, a flyer %.1f", rank, route[1], decent, flyer)
				)
				local expert = cross("swing", rank, r, { name = "expert", skill = EXPERT, pull = 1 }).time
				check(
					expert < flyer,
					string.format("well timed it beats a flyer (%.1f vs %.1f)", expert, flyer)
				)
				-- a flyer who dives and pulls out goes faster than one who holds the button: it stays a race
				local diver = cross("flight", rank, r, { name = "dive", dive = true }).time
				check(diver < flyer * 0.98, string.format("diving pays (%.1f vs %.1f)", diver, flyer))
				check(
					expert >= diver * 0.9 and diver >= expert * 0.9,
					string.format("neither runs away with it (%.1f, %.1f)", expert, diver)
				)
			end
			-- the air holds as well as a building
			local open, street = cross("swing", rank, 1), cross("swing", rank, 2)
			check(open.air == open.lines, "over open ground every line grabs the air")
			check(
				street.air < street.lines * 0.5,
				string.format(
					"among towers most hang from them (%d of %d in the air)",
					street.air,
					street.lines
				)
			)
			check(math.abs(open.time / street.time - 1) < 0.03, "and the swing is the same either way")
		end
		-- holding on and never timing anything still gets across, well behind
		local lazy = cross("swing", 0, 2, { name = "lazy", skill = { 9 }, pull = 99 })
		check(
			lazy.time ~= nil and lazy.time < cross("swing", 0, 2).time * 1.4,
			string.format("just holding the button still travels (%.1f s)", lazy.time or -1)
		)
	end)

	test("Overhaul mobility: a few good swings go from the street to a skyscraper's top", function()
		for _, row in { { 400, 4 }, { 500, 4 }, { 600, 5 } } do
			local x = sim(Config, {
				pick = "swing",
				boxes = towers,
				start = { 0, 3, 0 },
				climb = row[1],
				look = 0.7,
				skill = DECENT,
				pull = 2,
				most = 30,
			})
			print(
				string.format(
					"  mobility rework: street to %d studs up: %d swings, %.1f s",
					row[1],
					x.lines,
					x.time or -1
				)
			)
			check(
				x.time ~= nil and x.lines >= 2 and x.lines <= row[2],
				string.format("%d studs up in %d swings (at most %d)", row[1], x.lines, row[2])
			)
		end
	end)

	test("Overhaul mobility: a timed release goes well over the rooftops, a bad one still rises", function()
		local full = Momentum.full(M, "swing")
		local function rise(cfg: any, phase: number, look: number): number
			local a = phase * math.pi / 2
			local v = cfg.mobility.swing.maxSpeed
			local _, vy = SwingMath.release(cfg, 0, math.sin(a) * v, math.cos(a) * v, phase, look)
			return if vy > 0 then vy * vy / (2 * cfg.airGravity) else 0
		end
		local perfect, good, early, late =
			rise(full, 0.55, 0), rise(full, 0.3, 0), rise(full, 0, 0), rise(full, 0.97, 0)
		check(perfect >= 95, string.format("a perfect one throws the hero %.0f studs up", perfect))
		check(perfect > good and good > early, string.format("%.0f > %.0f > %.0f", perfect, good, early))
		check(
			early >= 10 and late >= 10,
			string.format("a badly timed one still rises (%.0f, %.0f)", early, late)
		)
		check(rise(full, 0.55, 0.7) >= 180, "looking up, it goes for the towers' tops")
		check(rise(M, 0.55, 0) >= 25, string.format("in a fight too (%.0f studs)", rise(M, 0.55, 0)))
		-- the grades and the cue agree, and never a gap between them
		check(SwingMath.grade(M, 0.55) == 3 and SwingMath.grade(M, 0.3) == 2, "perfect, good")
		check(SwingMath.grade(M, -0.5) == 1 and SwingMath.grade(M, 0.97) == 1, "early and late")
		local c = M.mobility.swing.travel.chain
		check(c[3] > c[2] and c[2] > c[1] and c[1] > 0, "each adds to the chain, a better one more")
		-- the line pull: speed along the swing, or height aimed up; inside the cap
		local _, vy, vz, add = SwingMath.yank(full, 0, -40, 180, 0)
		check(len3(0, vy, vz) > len3(0, -40, 180) + 20 and add > 0, "a pull along the swing is speed")
		local _, uy = SwingMath.yank(full, 0, -40, 180, 0.6)
		check(uy >= full.mobility.swing.yank.up, "aimed up it is height")
		local _, y3, z3 = SwingMath.yank(full, 0, 200, 200, 0)
		check(len3(0, y3, z3) <= full.mobility.swing.cap + 1e-6, "never over the cap")
	end)

	test(
		"Overhaul mobility: speed builds, holds through a landing, and eases off, never a hard cut",
		function()
			local st = Momentum.new()
			local dt = 1 / 60
			local function run(seconds: number, speed: number, going: boolean, fight: boolean)
				local worst = 0
				for _ = 1, math.floor(seconds / dt + 0.5) do
					local before = st.k
					Momentum.step(M, st, speed, going, fight, 1, nil, dt)
					worst = math.max(worst, before - st.k)
				end
				return worst
			end
			run(2, 100, true, false)
			local at2 = st.k
			check(at2 > 0.3 and at2 < 0.5, string.format("two seconds in: %.2f", at2))
			run(4, 100, true, false)
			check(st.k == 1, "full after the ramp")
			run(M.momentum.hold - 0.1, 0, false, false)
			check(st.k == 1, "a landing, a turn or a bump keeps it")
			local drop = run(1, 0, false, false)
			check(st.k > 0.2 and st.k < 1 and drop < 0.02, "then it bleeds off a little a frame")
			run(6, 100, true, false)
			drop = run(M.momentum.fightFade + 0.02, 200, true, true)
			check(st.k == 0 and drop < 0.03, "a fight takes it all back in under a second, smoothly")
			-- control speeds are the very same table: nothing in a fight changed
			for _, pick in PICKS do
				check(Momentum.config(M, pick, 0) == M, pick .. ": at zero it is today's Config.Move itself")
				local half = Momentum.config(M, pick, M.momentum.steps / 2)
				check(
					half ~= M and half == Momentum.config(M, pick, M.momentum.steps / 2),
					pick .. ": cached"
				)
			end
			check(
				M.flight.boost == 110 and M.mobility.speed.sprint == 100 and M.mobility.acrobat.cap == 75,
				"untouched"
			)
			-- one small step of speed at a time
			for _, pick in PICKS do
				local last = 0
				for l = 0, M.momentum.steps do
					local top = MoveMath.guardCap(Momentum.config(M, pick, l), { [pick] = true }, true, {})
					check(
						l == 0 or (top >= last - 1e-6 and top - last < 30),
						pick .. ": the caps rise in small steps"
					)
					last = top
				end
			end
			-- who is in a fight
			local F = Momentum.fighting
			check(
				F(M, 1, false, false) and not F(M, M.momentum.fight + 0.1, false, false),
				"hit or cast lately"
			)
			check(F(M, M.momentum.fight + 0.1, true, false), "a flagged hero longer")
			check(F(M, 1e9, false, true), "a trial, a race, a story scene")
		end
	)

	test("Overhaul mobility: the server never pulls an honest hero back, in or out of a fight", function()
		for _, rank in { 0, 3, 5 } do
			for _, pick in PICKS do
				for _, o in
					{
						{ name = "" },
						{ name = "expert", skill = EXPERT, pull = 1 },
						{ name = "dive", dive = true },
					}
				do
					local x = cross(pick, rank, 2, if o.name == "" then nil else o)
					for _, bursty in { false, true } do
						local fails = guard(pick, rank, x.path, nil, bursty)
						check(
							fails == 0,
							string.format(
								"%s rank %d %s %s: %d pull-backs",
								pick,
								rank,
								o.name,
								tostring(bursty),
								fails
							)
						)
					end
				end
				-- a fight starts at full speed: the device hears of it 0.35 s after the server and eases down
				local at = 12
				local x = sim(Config, {
					pick = pick,
					rank = rank,
					boxes = towers,
					start = { 0, 3, 0 },
					goal = ROUTE,
					skill = EXPERT,
					pull = 1,
					most = 20,
					fight = function(t: number): boolean
						return t >= at + 0.35
					end,
				})
				local fails = guard(pick, rank, x.path, at)
				check(fails == 0, string.format("%s rank %d into a fight: %d pull-backs", pick, rank, fails))
				-- and is back at today's speeds within about a second and a half of it
				local base = MoveRanks.config(M, pick, rank)
				local cap = MoveMath.guardCap(base, { [pick] = true }, true, {})
				local top = 0
				for _, p in x.path do
					if p.t >= at + 0.35 + 1.5 then
						top = math.max(top, p.flat)
					end
				end
				if pick ~= "leap" then
					check(
						top <= cap * 1.02 + 1,
						string.format("%s rank %d fights at %.0f (cap %.0f)", pick, rank, top, cap)
					)
				end
			end
		end
	end)

	test("Overhaul mobility: a fight that starts in a long fall brings the speed down in the air", function()
		for _, pick in { "leap", "acrobat", "swing", "speed" } do
			local st = Momentum.new()
			st.k = 1
			local x, y, vx, vy, t = 0, 900, 200, 0, 0
			local path = {}
			while y > 0 do
				local fight = t >= 1.35 -- the server's at 1, this device 0.35 s later
				Momentum.step(M, st, 200, true, fight, 1, nil, 1 / 60)
				local cfg = Momentum.config(M, pick, Momentum.level(M, st.k))
				if fight then
					vx = Momentum.fightDrag(vx, 0, MoveMath.speedCap(cfg, { [pick] = true }, true))
				end
				vy = math.max(-M.fall.terminal, vy - M.airGravity / 60)
				x, y, t = x + vx / 60, y + vy / 60, t + 1 / 60
				table.insert(path, { t = t, x = x, y = y, z = 0 })
			end
			local fails = guard(pick, 0, path, 1)
			check(fails == 0, string.format("%s falling %.1f s: %d pull-backs", pick, t, fails))
			check(
				vx <= MoveMath.speedCap(M, { [pick] = true }, true) + 1e-6,
				pick .. ": at its control speed"
			)
		end
	end)

	test("Overhaul mobility: cheats are still caught", function()
		for _, pick in PICKS do
			-- twice the travel speed
			local fast = {}
			for i = 0, 60 do
				table.insert(fast, { t = i / 10 + 1e-4, x = 0, y = 50, z = i * 60 })
			end
			check(guard(pick, 5, fast) > 10, pick .. ": 600 studs/s is pulled back")
			-- the travel speed in the middle of a fight
			local fight = {}
			for i = 0, 100 do
				table.insert(fight, { t = i / 10 + 1e-4, x = 0, y = 50, z = i * 24 })
			end
			check(guard(pick, 0, fight) == 0, pick .. ": 240 studs/s out of a fight is legal")
			if pick ~= "leap" then
				check(guard(pick, 0, fight, 1) > 10, pick .. ": in one it is pulled back")
			end
			-- a teleport is a strike
			local jump = {}
			for i = 0, 20 do
				table.insert(jump, { t = i / 10 + 1e-4, x = 0, y = 50, z = if i < 10 then i * 5 else 4000 })
			end
			local _, strikes = guard(pick, 5, jump)
			check(strikes >= 1, pick .. ": a teleport is a strike")
		end
	end)

	test("Overhaul mobility: every pick's travel stays inside its caps at every rank and step", function()
		check(#MoveRanks.check(M) == 0, table.concat(MoveRanks.check(M), "; "))
		for _, pick in PICKS do
			local lastTop = 0
			for r = 0, MoveRanks.max(M, pick) do
				local base = MoveRanks.config(M, pick, r)
				local top = base.mobility[pick].travel.top
				check(top >= lastTop, pick .. ": training never slows the travel")
				lastTop = top
				for l = 0, base.momentum.steps, 6 do
					local cfg = Momentum.config(base, pick, l)
					local cap = MoveMath.guardCap(cfg, { [pick] = true }, true, {})
					for what, v in MoveRanks.speeds(cfg, pick) do
						check(
							v <= cap * cfg.tolerance,
							string.format("%s rank %d step %d: %s %.0f over %.0f", pick, r, l, what, v, cap)
						)
					end
				end
				local t = base.mobility[pick].travel
				check(
					type(t.how) == "string" and type(t.phone) == "string",
					pick .. ": says how, on a phone too"
				)
				check(#t.how <= 100 and #t.phone <= 100, pick .. ": in a line or two")
			end
		end
		-- the streaming radius covers what the fastest hero reaches (default.project.json)
		local project = fs.readFile("default.project.json")
		local radius = tonumber(string.match(project, '"StreamingTargetRadius": (%d+)')) or 0
		check(radius / 300 >= 2, "two seconds of streamed city ahead of the fastest travel")
	end)

	test(
		"Overhaul mobility: runners go up walls, Leapers bound, Acrobats chain, each keeping its speed",
		function()
			local sp = Momentum.full(M, "speed")
			check(
				sp.mobility.speed.wallRun >= 150 and sp.mobility.speed.wallDrain == 0,
				"up a wall, no stamina"
			)
			local up = 500 / sp.mobility.speed.wallRun
			check(up < 4, string.format("a 500-stud tower in %.1f s", up))
			-- bounds grow
			local st = Momentum.new()
			local last, vx = 0, 0
			for i = 1, 6 do
				local cfg = Momentum.config(M, "leap", Momentum.level(M, st.k))
				local bx, by = MoveMath.leapBound(cfg, vx, 0, 1, 0)
				local far = bx * 2 * by / cfg.airGravity
				check(
					far >= last - 1 and (i > 4 or far > last + 1),
					string.format("bound %d carries %.0f studs", i, far)
				)
				last, vx = far, bx
				for _ = 1, 150 do
					Momentum.step(M, st, 200, true, false, M.mobility.leap.travel.rate, nil, 1 / 60)
				end
				Momentum.trick(st, M.mobility.leap.travel.grow)
			end
			check(last >= 450, string.format("up to %.0f studs a bound", last))
			-- the Acrobat: a chain keeps its speed, a plain run does not reach the top
			local ac = Momentum.full(M, "acrobat")
			local x, y, z = MoveMath.acroJump(ac, 0, 200, 0, 1)
			check(
				z >= 200 and len3(x, y, z) <= ac.mobility.acrobat.cap * ac.tolerance,
				"an air jump at speed keeps it"
			)
			local jx, jy, jz = 0, 0, 38
			for _ = 1, 6 do
				jx, jy, jz = MoveMath.acroJump(M, jx, jz, 0, 1)
			end
			check(
				len3(jx, jy, jz) <= M.mobility.acrobat.cap * M.tolerance,
				"and in a fight a chain never runs over the server's cap"
			)
			check(M.mobility.acrobat.travel.ground < 1, "tricks open the rest")
		end
	)

	test("Overhaul mobility: the touch steering help goes round a building, never off a smash", function()
		local ST = M.momentum.steer
		-- a wall ahead at a slant, open to the right past 20 degrees
		local function slant(yaw: number, _reach: number): (number?, number)
			if yaw >= 14 then
				return nil, 0
			end
			return 60, 0.6
		end
		check(SteerHelp.want(ST, 150, slant) > 0.3, "turns toward the open side")
		check(SteerHelp.want(ST, 150, function(yaw, reach)
			local g, s = slant(-yaw, reach)
			return g, s
		end) < -0.3, "either side")
		check(SteerHelp.want(ST, 30, slant) == 0, "not on foot")
		check(SteerHelp.want(ST, 150, function()
			return nil, 0
		end) == 0, "nothing ahead: hands off")
		check(SteerHelp.want(ST, 150, function(yaw)
			if yaw >= 14 then
				return nil, 0
			end
			return 60, 0.99
		end) == 0, "head-on is meant: a smash, a climb, a wall run")
		local near = SteerHelp.want(ST, 150, function(yaw)
			return if yaw >= 14 then nil else 15, 0.6
		end)
		check(near > SteerHelp.want(ST, 150, slant), "harder the closer it is")
		check(ST.rate <= 120, "gently")
	end)

	test("Overhaul mobility: the city answers a fast pass inside every preset's budget", function()
		local W = Config.Fx.travel
		for _, name in { "low", "medium", "high" } do
			local d, l = PassReact.dust(W, name, 60, 3)
			check(d == 0 and l == 0, name .. ": nothing at a run")
			d, l = PassReact.dust(W, name, 210, 3)
			check(d >= 1 and d + l <= 6, string.format("%s: %d puffs, %d litter a beat", name, d, l))
			check(PassReact.dust(W, name, 210, 60) == 0, name .. ": nothing from up high")
			check(PassReact.glints(W, name, 220) <= 6, name .. ": a few glints")
			check(PassReact.alarms(W, name, 200, 10, 0, 99, 0), name .. ": a car close by goes off")
			check(not PassReact.alarms(W, name, 200, 10, 3, 99, 0), name .. ": never a street of them")
		end
		check(
			not PassReact.rattles(W, 60, 10, 99) and PassReact.rattles(W, 180, 10, 99),
			"windows rattle at speed"
		)
		check(not PassReact.rattles(W, 180, 10, 0.1), "with a gap between")
		check(Config.Life.sounds.alarm ~= nil and Config.Life.sounds.rattle ~= nil, "their sounds")
		check(has("src/client/init.client.luau", "TravelFx.init()"), "it runs")
	end)

	test("Overhaul mobility: rivals swing on the air as strongly as off a roof", function()
		local k = DuelMoves.kit(Config, "swing", nil, false)
		check(k.skySpeed == k.swing and (k.skyUp or 0) > 0, "one swing speed")
		check(
			DuelMoves.kit(Config, "speed").run
				== M.mobility.speed.sprint * Config.Duel.mobility.kits.speed.pace,
			"at the control speeds"
		)
	end)

	-- The real controller (MoveController, InputController, TravelSpeed from the built place) moving a body over boxes
	-- (tests/device_ride.luau): it does what the bots above do, with the real buttons
	if T.placePath then
		local roblox = require("@lune/roblox")
		local UiSim = require("./uisim")
		local deviceRide = require("./device_ride")
		local trees: any = nil
		local function ride(o: any): any
			trees = trees or UiSim.load(roblox.deserializePlace(fs.readFile(T.placePath)))
			o.trees = trees
			return deviceRide(Config, o)
		end
		local function clean(r: any, what: string)
			check(#r.sim.errors == 0, what .. ": " .. tostring(r.sim.errors[1]))
		end
		-- a player on Fly: holds it to swing, lets go as the line turns gold, presses again as the hero falls
		local function swinger(r: any)
			local fly = r.input.isDown("Fly")
			local mode = r.mc.mode
			if mode == "swing" and fly and r.mc.swingPose.grade == 3 and r.mc.swingPose.phase > 0.5 then
				r.input.set("Fly", false)
			elseif mode == "ground" and fly then
				r.input.set("Fly", false)
			elseif mode ~= "swing" and not fly and r.mc.velocity.Y <= 0 then
				r.input.set("Fly", true)
			end
		end

		test("Overhaul mobility: on the device: a swinger crosses, over ground and between towers", function()
			for _, boxes in { {}, towers } do
				local r = ride({ pick = "swing", boxes = boxes })
				local shots, air = 0, 0
				r.mc.SwingShot:Connect(function(_, _, inAir)
					shots += 1
					air += if inAir then 1 else 0
				end)
				local path = {}
				local time = r.run(40, function()
					swinger(r)
					local p = r.pos()
					table.insert(path, { t = r.t + 1e-4, x = p.X, y = p.Y, z = p.Z })
				end, function()
					return r.pos().Z >= 2600
				end)
				clean(r, "the swing")
				check(r.pos().Z >= 2600 and time < 17.5, string.format("2,600 studs in %.1f s", time))
				check(math.abs(r.pos().X) < 6, string.format("down the street's middle (%.1f)", r.pos().X))
				check(r.mc.momentum.k == 1, "at full chain")
				if #boxes == 0 then
					check(air == shots and shots >= 6, "every line grabbed the air")
				else
					check(air < shots * 0.5, string.format("%d of %d lines on buildings", shots - air, shots))
				end
				check(guard("swing", 0, path) == 0, "the server's check never pulls it back")
			end
		end)

		test(
			"Overhaul mobility: on the device: up a tower, no way up by mashing, never out of a swing",
			function()
				local r = ride({ pick = "swing", boxes = towers, look = 0.7 })
				local lines = 0
				r.mc.SwingShot:Connect(function()
					lines += 1
				end)
				r.run(20, function()
					swinger(r)
				end, function()
					return r.pos().Y >= 500
				end)
				clean(r, "the climb")
				check(
					r.pos().Y >= 500 and lines <= 5,
					string.format("%.0f studs up in %d swings", r.pos().Y, lines)
				)
				-- mashing the button lifts nobody
				r = ride({ pick = "swing" })
				local high = 0
				r.run(8, function()
					r.input.set("Fly", (r.t % 0.2) < 0.1)
					high = math.max(high, r.pos().Y)
				end)
				clean(r, "mashing")
				check(high < 40, string.format("mashing gets %.0f studs up", high))
				-- the piece the line hangs from breaks: the air takes over, the swing goes on
				r = ride({ pick = "swing", boxes = towers })
				r.run(3, function()
					swinger(r)
				end)
				r.run(3, function()
					swinger(r)
				end, function()
					return r.mc.mode == "swing" and not r.mc.swingPose.air and r.mc.swingPose.phase < -0.1
				end)
				check(r.mc.mode == "swing" and not r.mc.swingPose.air, "on a building's line")
				r.wall.Parent = nil
				r.frame()
				check(r.mc.mode == "swing" and r.mc.swingPose.air == true, "still swinging, on the air")
				clean(r, "a broken anchor")
				-- the line pull, once a cooldown, for some stamina
				r = ride({ pick = "swing" })
				r.run(4, function()
					swinger(r)
				end)
				r.run(3, function()
					swinger(r)
				end, function()
					return r.mc.mode == "swing"
				end)
				local before, bar = r.mc.velocity.Magnitude, r.mc.stamina
				r.input.set("Boost", true)
				r.input.set("Boost", false)
				r.frame()
				check(r.mc.velocity.Magnitude > before + 10, "Boost mid-swing pulls the line")
				check(r.mc.stamina < bar, "for some stamina")
				check(not r.mc.pullLine(false), "then it rests a moment")
				clean(r, "the pull")
			end
		)

		test("Overhaul mobility: on the device: every pick's one button on a phone", function()
			local worst, best = 0, math.huge
			for _, pick in PICKS do
				local r = ride({ pick = pick, device = "touch" })
				local hold: string? = nil
				local path = {}
				local time = r.run(40, function()
					if pick == "flight" and r.t == 0 then
						r.input.set("Fly", true) -- the double tap that takes off
						r.input.set("Fly", false)
					end
					-- MOVE held, the way the Hud does it: let go (and hold again) only to release a swing
					if hold == "Fly" and r.mc.mode == "swing" and r.mc.swingPose.grade == 3 then
						r.input.set("Fly", false)
						hold = nil
					elseif not hold and (pick ~= "swing" or r.mc.mode == "ground" or r.mc.velocity.Y < 0) then
						hold = r.mc.travelHold()
						r.input.set(hold, true)
					elseif pick == "swing" and hold == "Fly" and r.mc.mode == "ground" then
						r.input.set("Fly", false)
						hold = nil
					end
					local p = r.pos()
					table.insert(path, { t = r.t + 1e-4, x = p.X, y = p.Y, z = p.Z })
				end, function()
					return r.pos().Z >= 2600
				end)
				clean(r, pick)
				check(
					r.pos().Z >= 2600,
					string.format("%s: 2,600 studs with one thumb (%.0f)", pick, r.pos().Z)
				)
				worst, best = math.max(worst, time), math.min(best, time)
				check(guard(pick, 0, path) == 0, pick .. ": never pulled back")
			end
			check(worst / best <= 1.15, string.format("%.1f to %.1f s", best, worst))
		end)

		test(
			"Overhaul mobility: on the device: a fight takes the speed back, walls and water carry on",
			function()
				for _, pick in PICKS do
					local r = ride({ pick = pick })
					local drop, was = 0, 0
					r.run(7, function()
						-- the body's own flat speed: how much of it one frame takes
						local body = r.root.AssemblyLinearVelocity
						local now = math.sqrt(body.X * body.X + body.Z * body.Z)
						drop, was = math.max(drop, was - now), now
						if pick == "swing" then
							swinger(r)
						else
							if pick == "flight" and r.t == 0 then
								r.input.set("Fly", true)
								r.input.set("Fly", false)
							end
							r.input.set("Boost", true)
							if pick == "leap" or pick == "acrobat" then
								r.input.set("Leap", (r.t % 0.8) < 0.06)
							end
						end
					end)
					local v = r.mc.velocity
					local fast = math.sqrt(v.X * v.X + v.Z * v.Z)
					check(fast > 150, string.format("%s: %.0f studs/s after 7 s", pick, fast))
					check(
						drop < 40,
						string.format("%s: taps, glides and rolls never cut it (%.0f in a frame)", pick, drop)
					)
					r.fight(true)
					r.run(1.3)
					v = r.mc.velocity
					local cap = MoveMath.speedCap(M, { [pick] = true }, true)
					local slow = math.sqrt(v.X * v.X + v.Z * v.Z)
					check(
						slow <= cap + 1 and r.mc.momentum.k == 0,
						string.format("%s: %.0f in a fight", pick, slow)
					)
					check(r.mc.config() == r.sim:require("Config").Move, pick .. ": on today's own numbers")
					clean(r, pick)
				end
				-- a runner looks up the tower: straight up it, off the top still running
				local tower = { { x = 0, z = 300, sx = 80, sz = 80, base = 0, top = 500 } }
				local r = ride({ pick = "speed", boxes = tower })
				local ran = false
				r.look = 0.4
				local time = r.run(20, function()
					r.input.set("Boost", true)
					ran = ran or r.mc.mode == "wall"
				end, function()
					return r.pos().Z > 345
				end)
				check(ran and r.pos().Y > 480, string.format("up and over in %.1f s", time))
				local v = r.mc.velocity
				check(math.sqrt(v.X * v.X + v.Z * v.Z) > 90, "still running")
				clean(r, "the wall")
				-- across water
				r = ride({ pick = "speed", water = true })
				r.run(6, function()
					r.input.set("Boost", true)
				end)
				check(r.mc.mode == "water" and r.pos().Z > 700, "and across water at speed")
				clean(r, "the water")
				-- Sky Hook (rank 5's second move): straight up, told to the server
				local moves = table.create(#PICKS * 2, 0)
				moves[MoveRanks.slotOf(M, "swing", 5) :: number] = 2
				r = ride({
					pick = "swing",
					rank = 5,
					level = 50,
					moves = moves,
					look = 0.9,
					start = require("@lune/roblox").Vector3.new(0, 60, 0),
				})
				r.input.set("Leap", true)
				r.run(0.3)
				r.input.set("Leap", false)
				local y = r.pos().Y
				r.input.set("Fly", true)
				r.run(1)
				check(r.pos().Y > y + 120, string.format("Sky Hook: %.0f studs up", r.pos().Y - y))
				local told = false
				for _, m in r.sent do
					told = told or m[1] == "MoveAct"
				end
				check(told, "the server hears of it")
				clean(r, "Sky Hook")
			end
		)
	end

	test("Overhaul mobility: the runtime path: device, server, phone button and tips", function()
		local mc = "src/client/Controllers/MoveController.luau"
		check(
			has(mc, "feel.travelStep(dt)") and has(mc, "Momentum.config(fs.trained, mobility(), level)"),
			"the device moves with it"
		)
		check(
			has(mc, "feel.pullLine(os.clock())") and has(mc, 'out.boost = "PULL"'),
			"Boost mid-swing pulls the line"
		)
		check(
			has(mc, "swingPart, swingSky, swingAnchor = nil, true, swingPivot"),
			"a broken anchor: the air takes over"
		)
		local mg = "src/server/Services/MoveGuard.luau"
		check(
			has(mg, 'SetAttribute("InFight"') and has(mg, "Momentum.guardStep("),
			"the server says fight and caps"
		)
		check(has("src/server/Services/TrialService.luau", "MoveGuard.holdPace("), "trials keep their pace")
		check(has("src/server/Services/SideQuestService.luau", "MoveGuard.holdPace("), "races too")
		check(
			has("src/server/Services/MoveActService.luau", "ACTS.skyHook"),
			"Sky Hook is granted by the server"
		)
		check(
			has("src/client/Ui/Hud.luau", "MoveController.travelHold()")
				and has("src/client/Ui/Hud.luau", "MoveController.pullLine("),
			"a phone's MOVE is the one button to go fast"
		)
		check(has("src/client/Fx/SwingFx.luau", "pose.grade == 3"), "the line shows the moment to let go")
		check(
			has("src/client/Controllers/CameraController.luau", "CameraController.steerHelp(dt)"),
			"the steering help"
		)
		check(
			Config.Audio.sounds.swingReady ~= nil and Config.Audio.haptics.swingReady ~= nil,
			"a tick and a buzz"
		)
	end)
end
