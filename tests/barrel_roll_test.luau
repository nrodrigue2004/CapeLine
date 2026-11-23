-- Barrel Roll (nate 2026-11-23, Everything Left 874: "he doesn't like the Phase ability on Flight; remove it or
-- replace it with something better", then Barrel Roll over Sky Slam): Flight rank 5's corkscrew dodge in Phase's
-- place (Config.Move.moves.barrelRoll). The pure rules (MoveActs.rollSide / rollTap / rollWay / rollReach /
-- rollSpiral), the saved pick (the rank-5 option index, so an old Phase pick is a Barrel Roll pick), the grant and
-- the caps, the words per device, the roll's pose, and that the server and the device are wired. What it looks
-- and feels like is on the Studio list (Tasks.md 1493-1499). Called from tests/run.luau; ONLY="Barrel Roll".

local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local M = Config.Move
	local R = M.moves.barrelRoll
	local MoveActs = require("../src/shared/MoveActs")
	local MoveRanks = require("../src/shared/MoveRanks")
	local MoveMath = require("../src/shared/MoveMath")
	local MoveCheck = require("../src/shared/MoveCheck")
	local ProfileSchema = require("../src/shared/ProfileSchema")
	local HeroAnim = require("../src/shared/HeroAnim")
	local Remotes = require("../src/shared/Remotes")

	local function has(path: string, needle: string): boolean
		return string.find(fs.readFile(path), needle, 1, true) ~= nil
	end
	local function near(a: number, b: number): boolean
		return math.abs(a - b) <= 1e-6
	end

	test("Barrel Roll: takes Flight rank 5 beside Blazing Ram, and an old Phase pick stays picked", function()
		check(M.moves.phase == nil, "the Phase move is gone")
		local opts = MoveRanks.options(M, "flight", 5)
		check(
			opts ~= nil and opts[1] == "barrelRoll" and opts[2] == "blazeRam",
			"rank 5: Barrel Roll or Blazing Ram"
		)
		check(MoveActs.pickOf(M, "barrelRoll") == "flight", "a Flight move")
		check(MoveActs.num(M, "barrelRoll") == 3, "the Phase move's wire number (3)")
		-- mobMoves saves the option's index (1 or 2), never the id: a save that picked Phase (option 1) now holds
		-- Barrel Roll, with no migration and no save version
		local ranks = MoveRanks.withRank(M, nil, "flight", 5)
		local moves = MoveRanks.withChoice(M, nil, "flight", 5, 1)
		check(MoveRanks.moveOf(M, ranks, moves, "flight", 5) == "barrelRoll", "option 1 is Barrel Roll")
		local p = ProfileSchema.load(nil)
		local c = p.characters[1]
		c.mobility = "flight"
		c.mobRanks = ranks
		c.mobMoves = moves
		local back = ProfileSchema.load(p)
		local c2 = back.characters[1]
		check(
			MoveRanks.moveOf(M, c2.mobRanks, c2.mobMoves, "flight", 5) == "barrelRoll",
			"a saved rank-5 pick loads as Barrel Roll"
		)
	end)

	test("Barrel Roll: the stick's side, the double tap, the way and the reach", function()
		check(
			MoveActs.rollSide(R, 1, 0) == 1 and MoveActs.rollSide(R, -1, 0) == -1,
			"A and D: left and right"
		)
		check(MoveActs.rollSide(R, 0.5, 0) == 0, "a soft push is no roll")
		check(MoveActs.rollSide(R, 0.9, 0.8) == 0, "a diagonal (forward and sideways) is no roll")
		check(MoveActs.rollSide(R, 0, 1) == 0, "forward is no roll")
		check(
			MoveActs.rollTap(R, 0, R.tap - 0.01) and not MoveActs.rollTap(R, 0, R.tap + 0.05),
			"a quick double tap"
		)
		check(not MoveActs.rollTap(R, -math.huge, 0), "a first tap only marks it")
		-- the camera looking along -Z: its right is +X
		local x, z = MoveActs.rollWay(0, -1, 1)
		check(near(x, 1) and near(z, 0), "right of -Z is +X")
		x, z = MoveActs.rollWay(0, -5, -1)
		check(near(x, -1) and near(z, 0), "left is -X, a unit way")
		x, z = MoveActs.rollWay(1, 0, 1)
		check(near(x, 0) and near(z, 1), "right of +X is +Z")
		check(MoveActs.rollReach(R, nil) == R.range, "open air: the whole roll")
		check(MoveActs.rollReach(R, 15) == 12, "a wall: short of it")
		check(MoveActs.rollReach(R, R.min + 1) == 0, "no room: no roll")
		local a0, u0, f0 = MoveActs.rollSpiral(R, 0, 20, 1)
		local a1, u1, f1 = MoveActs.rollSpiral(R, 1, 20, 1)
		check(a0 == 0 and near(a1, 20), "the spiral runs the length of the path")
		check(
			near(u0, R.spiral) and near(f0, 0) and near(u1, R.spiral) and math.abs(f1) < 1e-6,
			"a whole turn round"
		)
		local _, _, fr = MoveActs.rollSpiral(R, 0.25, 20, 1)
		local _, _, fl = MoveActs.rollSpiral(R, 0.25, 20, -1)
		check(fr > 0 and fl < 0, "it turns the roll's way")
	end)

	test("Barrel Roll: numbers, the grant and words on every device", function()
		for _, k in
			{ "tap", "side", "fwd", "range", "min", "time", "dodge", "radius", "coeff", "knock", "stamina" }
		do
			check(type(R[k]) == "number" and R[k] > 0, k .. " is set")
		end
		check(R.range >= 15 and R.range <= 40 and R.time <= 0.5, "a short, fast roll")
		check(R.dodge >= R.time and R.dodge <= 0.6, "the dodge covers the roll, briefly")
		check(R.cooldown >= 2 and R.min < R.range, "a cooldown and a shortest roll")
		-- faster than the cruise cap on every rank, so the server grants it (MoveGuard.grant), no pull-back
		for r = 0, 5 do
			local cfg = MoveRanks.config(M, "flight", r)
			local cap = MoveMath.guardCap(cfg, { flight = true }, false, {})
			local st = MoveCheck.new(0, 50, 0, 0)
			MoveCheck.grant(st, R.range + 8, 0)
			local fails, x, t = 0, 0, 0
			while t < 2 do
				t += 0.1
				x = if t <= R.time + 1e-6
					then R.range * math.min(1, t / R.time)
					else x + cfg.flight.cruise * 0.1
				local ok, _, wait = MoveCheck.sample(st, x, 50, 0, t, cap, M, Config.Safety)
				if not ok and not wait then
					fails += 1
				end
			end
			check(fails == 0, "rank " .. r .. ": a granted roll is never pulled back")
		end
		local seen = {}
		for _, device in { "mouse", "gamepad", "touch" } do
			local t = MoveActs.howTo(M, "barrelRoll", device)
			check(not string.find(t, "{", 1, true), device .. ": named: " .. t)
			seen[t] = true
		end
		check(string.find(MoveActs.howTo(M, "barrelRoll", "mouse"), "A or D", 1, true) ~= nil, "PC: A or D")
		check(string.find(MoveActs.howTo(M, "barrelRoll", "gamepad"), "LT", 1, true) ~= nil, "pad: LT")
		check(string.find(MoveActs.howTo(M, "barrelRoll", "touch"), "ROLL", 1, true) ~= nil, "touch: ROLL")
		check(Config.Icons.mobmove.barrelRoll ~= nil and Config.Icons.mobmove.phase == nil, "its card's icon")
	end)

	test("Barrel Roll: a full turn about the flight axis on every device", function()
		check(
			HeroAnim.modeIndex.barrelRoll == #HeroAnim.MODES,
			"a mode appended (the indexes before it kept)"
		)
		check(Remotes.MoveMode.schema[1].max == #HeroAnim.MODES, "MoveMode carries it")
		check(HeroAnim.modeClip("barrelRoll", 60, false, nil, { side = 1 }) == "barrelRoll", "to the right")
		check(HeroAnim.modeClip("barrelRoll", 60, false, nil, { side = -1 }) == "barrelRollL", "to the left")
		local clip = HeroAnim.CLIPS.barrelRoll
		check(clip ~= nil and not clip.loop and near(clip.dur, R.time), "a one-shot as long as the roll")
		local s0 = HeroAnim.sample("barrelRoll", 0).Root
		local s1 = HeroAnim.sample("barrelRoll", R.time).Root
		local sl = HeroAnim.sample("barrelRollL", R.time).Root
		check(s0 and s1 and near(s0[3], 0) and near(s1[3], -360), "a whole turn about the flight axis")
		check(sl and near(sl[3], 360), "the left one turns the other way")
	end)

	test("Barrel Roll: the server checks, grants, dodges and flings; the device rolls", function()
		local ms = "src/server/Services/MoveActService.luau"
		check(has(ms, "ACTS.barrelRoll = function("), "the move on the server")
		check(
			has(ms, "len > m.range + 1 or len < m.min - 1")
				and has(ms, "math.abs(dir.Y) > len * 0.2")
				and has(ms, 'take(hero, "barrelRoll", m.cooldown)'),
			"its length, flat, and the cooldown"
		)
		check(has(ms, "MoveGuard.grant(hero, len + 8)"), "a granted distance")
		check(
			has(ms, "hero.dodgeUntil = math.max(hero.dodgeUntil or 0, os.clock() + m.dodge)"),
			"the dodge window"
		)
		check(
			has(ms, 'CombatService.moveHit(hero, p, m.radius, m.coeff * share, "knockback", 0.3, m.knock)')
				and has(ms, "VehicleService.hit(p, m.radius)"),
			"robots flung, cars flipped"
		)
		local mc = "src/client/Controllers/MoveController.luau"
		check(has(mc, "rollWatch(now) -- Barrel Roll"), "the double tap in flight")
		check(has(mc, "barrelRoll(rollStick())"), "pad and phone: the stick and Boost")
		check(has(mc, 'out.boost = "ROLL"'), "the BOOST button reads ROLL")
		check(
			has(mc, 'MoveController.act("barrelRoll", root.Position, dir * reach, m.cooldown, 0, 0, side)'),
			"told"
		)
		check(has("src/client/Controllers/HeroAnimator.luau", 'return "barrelRoll"'), "posed and sent")
		check(has("src/client/Controllers/MoveActClient.luau", 'elseif id == "barrelRoll" then'), "drawn")
		check(
			has("src/client/Controllers/MoveActClient.luau", "CameraController.lean(way)"),
			"the camera leans"
		)
	end)
end
