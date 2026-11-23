-- The feel moves (nate, 2026-11-23, Everything Left 879; Config.Move.feel, Shared.FeelMath, Shared.FeelAnim): the
-- power slide, the landing roll, the wall kick-jump and the ledge vault for every pick; the ground-pound bounce for
-- Leaping, the dolphin leap for Super-speed and the lamp-post swing for the Acrobat. Checked here:
--   * the rules (FeelMath) and the pick gates
--   * the server never pulls a hero back for them: every move's top speed sits inside the hero's own cap at every
--     rank of every pick, and a run into each move walks through MoveCheck without a fail
--   * the poses (FeelAnim in HeroAnim: modes, clips, MoveMode's range, transitions)
--   * the wiring: MoveController's modes, signals and touch words, the poles' tags, FeelFx's sound rows and particle
--     kinds, no landing beat or landing pose over a roll
-- Called from tests/run.luau: require("./feel_test")({ test = test, check = check, Config = Config })
-- ONLY="Feel moves" runs just these.

local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local FeelMath = require("../src/shared/FeelMath")
	local MoveMath = require("../src/shared/MoveMath")
	local MoveCheck = require("../src/shared/MoveCheck")
	local MoveRanks = require("../src/shared/MoveRanks")
	local HeroAnim = require("../src/shared/HeroAnim")
	local FeelAnim = require("../src/shared/FeelAnim")
	local Remotes = require("../src/shared/Remotes")
	local M = Config.Move
	local F = M.feel

	local function src(path: string): string
		return fs.readFile(path)
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end
	local function near(a: number, b: number, tol: number): boolean
		return math.abs(a - b) <= tol
	end

	test(
		"Feel moves: config and pick gates (slide, roll, kick, vault everyone's; pole, bounce, dolphin one pick's)",
		function()
			for _, k in { "slide", "roll", "kick", "vault", "bounce", "dolphin", "pole" } do
				check(type(F[k]) == "table", k .. " has its numbers")
			end
			for _, pick in M.mobilityOrder do
				for _, k in { "slide", "roll", "kick", "vault" } do
					check(FeelMath.has(M, k, pick), k .. " is " .. pick .. "'s too")
				end
				check(
					FeelMath.has(M, "pole", pick) == (pick == "acrobat"),
					"the pole swing is the Acrobat's only"
				)
				check(
					FeelMath.has(M, "bounce", pick) == (pick == "leap"),
					"the pound bounce is Leaping's only"
				)
				check(
					FeelMath.has(M, "dolphin", pick) == (pick == "speed"),
					"the dolphin leap is Super-speed's only"
				)
			end
			check(not FeelMath.has(M, "nothing", "flight"), "an unknown move is no one's")
			check(
				#F.bounce.up >= 2 and F.bounce.up[1] < F.bounce.up[#F.bounce.up],
				"each bounce in a row is higher"
			)
			check(F.pole.turn[1] == 180 and F.pole.turn[2] == 270, "the pole swing goes 180 to 270 degrees")
			check(F.kick.max == 2, "a couple of kicks in a row")
		end
	)

	test(
		"Feel moves: the power slide keeps and boosts the run, slides under cover, hops out with the speed",
		function()
			check(not FeelMath.slideCan(M, "flight", 28, false, 9), "walking into Down is no slide")
			check(FeelMath.slideCan(M, "flight", 28, true, 9), "sprinting into Down slides")
			check(not FeelMath.slideCan(M, "flight", 20, true, 9), "too slow: no slide")
			check(FeelMath.slideCan(M, "speed", 60, false, 9), "Super-speed's run is its sprint")
			check(not FeelMath.slideCan(M, "flight", 28, true, 0.1), "not again at once (cooldown)")
			local s = FeelMath.slideStart(M, "flight", 28)
			check(s > 28 and s <= 28 + F.slide.add, "a slight boost (got " .. s .. ")")
			check(
				FeelMath.slideStart(M, "speed", 100) <= M.mobility.speed.cap,
				"never past Super-speed's own cap"
			)
			check(FeelMath.slideStart(M, "speed", 100) >= 100, "never slower than the entry")
			local v, done = FeelMath.slideStep(M, s, 0.1, false, 0.1)
			check(v == s and not done, "held at the start")
			v, done = FeelMath.slideStep(M, s, 0.5, false, 0.1)
			check(v < s and not done, "then friction")
			local _, over = FeelMath.slideStep(M, s, F.slide.time, false, 0.016)
			check(over, "over at its time")
			local low, under = FeelMath.slideStep(M, 5, F.slide.time + 0.3, true, 0.016)
			check(not under and low >= F.slide.endSpeed, "under a low roof it carries on")
			local _, capped = FeelMath.slideStep(M, 20, F.slide.maxTime, true, 0.016)
			check(capped, "but not forever")
			local jx, jy, jz = FeelMath.slideJump(M, 30, 0)
			check(jx >= 30 and jy == F.slide.jump.up and jz == 0, "the slide-jump carries the speed")
			check(
				has("src/client/Controllers/MoveController.luau", 'setMode("powerSlide")'),
				"MoveController slides"
			)
			check(
				has("src/client/Controllers/MoveController.luau", 'H.down = "SLIDE"'),
				"the touch DOWN button says SLIDE"
			)
		end
	)

	test("Feel moves: the landing roll keeps the speed on a hard landing on the move", function()
		check(FeelMath.rollCan(M, 60, 30, 1, false), "a hard landing with the stick held rolls")
		check(not FeelMath.rollCan(M, 60, 30, 0, false), "no stick, no tap: an ordinary landing")
		check(FeelMath.rollCan(M, 30, 30, 0, true), "a Leap tap rolls a smaller drop")
		check(not FeelMath.rollCan(M, 15, 30, 0, true), "a hop is no roll")
		check(not FeelMath.rollCan(M, 80, 4, 1, false), "standing still: no roll")
		local start = FeelMath.rollSpeed(M, 50, 20, 0)
		check(near(start, 50 * F.roll.keep, 1e-6), "starts at most of the landing's speed")
		check(near(FeelMath.rollSpeed(M, 50, 20, F.roll.time), 20, 1e-6), "ends at the run")
		check(FeelMath.rollSpeed(M, 500, 20, 0) <= F.roll.max, "capped")
		check(has("src/client/Fx/SpeedFx.luau", "if not rolled then"), "a roll has no time beat")
		check(has("src/client/Fx/EmoteFx.luau", "not rolled"), "nor a landing pose over it")
	end)

	test("Feel moves: the wall kick-jump, a couple in a row, off and up from the wall", function()
		check(FeelMath.kickCan(M, 0, 0.5, 9), "one")
		check(FeelMath.kickCan(M, 1, 0.5, 0.5), "two")
		check(not FeelMath.kickCan(M, 2, 0.5, 0.5), "then touch the ground")
		check(not FeelMath.kickCan(M, 0, 0.05, 9), "not the moment the jump starts")
		check(not FeelMath.kickCan(M, 1, 0.5, 0.05), "not twice in a frame")
		-- a wall facing +x, running along +z into it a little
		local vx, vy, vz = FeelMath.kickLaunch(M, 1, 0, -10, 20)
		check(
			vx > 0 and vy == F.kick.up and near(vz, 20 * F.kick.keep, 1e-6),
			"out, up, the run along it kept"
		)
		local ax, ay = FeelMath.kickLaunch(M, 1, 0, 0, 0, 55, 35)
		check(ax == 35 and ay == 55, "the Acrobat's own kick numbers win")
		local mc = src("src/client/Controllers/MoveController.luau")
		check(
			string.find(mc, 'pick ~= "leap" and pick ~= "acrobat" and feel.feelKick(now)', 1, true) ~= nil,
			"Leaping keeps its bounces"
		)
	end)

	test("Feel moves: the ledge vault over a car or onto a roof lip", function()
		check(FeelMath.vaultKind(M, 0, 1, 0, 20) == nil, "a curb is stepped, not vaulted")
		check(FeelMath.vaultKind(M, 0, 4, 0, 20) == "over", "a car: over it")
		check(FeelMath.vaultKind(M, 0, 4, nil, 20) == "onto", "a deep thing: onto it")
		check(FeelMath.vaultKind(M, 0, 6.5, nil, 20) == "onto", "a roof lip in reach: onto it")
		check(FeelMath.vaultKind(M, 0, 12, nil, 20) == nil, "a wall: the climbs stay")
		check(FeelMath.vaultKind(M, 0, 4, 0, 3) == nil, "walking: no vault")
		local h, t, exit = FeelMath.vaultArc(M, 0, 4, 10)
		check(h > 4 and t == F.vault.time and exit >= F.vault.exit, "over the top, quick, leaving at speed")
	end)

	test("Feel moves: the pound bounce (Leaping) rewards the timed Leap", function()
		check(select(1, FeelMath.bounceCan(M, 0.1, true, 0)), "a Leap just after a pound bounces")
		check(select(1, FeelMath.bounceCan(M, -0.1, true, 0)), "and just before")
		check(not select(1, FeelMath.bounceCan(M, 0.5, true, 0)), "too late")
		check(not select(1, FeelMath.bounceCan(M, 0.1, false, 40)), "an ordinary landing does not bounce")
		check(select(1, FeelMath.bounceCan(M, 0.1, false, F.bounce.diveFall)), "a big dive landing does")
		local _, perfect = FeelMath.bounceCan(M, 0.05, true, 0)
		check(perfect, "on the beat: PERFECT")
		check(FeelMath.bounceUp(M, 0, true) > FeelMath.bounceUp(M, 0, false), "a perfect one goes higher")
		check(FeelMath.bounceUp(M, 2, false) > FeelMath.bounceUp(M, 0, false), "and a chain higher")
		check(
			FeelMath.chainStep(1.2, 0, 0.5, 2) == 1 and FeelMath.chainStep(1.2, 1, 5, 2) == 0,
			"chains reset"
		)
		check(FeelMath.chainStep(1.2, 2, 0.5, 2) == 2, "and stop at the top")
	end)

	test("Feel moves: the dolphin leap (Super-speed) from the surface, chained", function()
		check(FeelMath.dolphinCan(M, 1, 50, 60, 9), "fast at the surface")
		check(not FeelMath.dolphinCan(M, 10, 50, 60, 9), "deep water keeps the sea rules")
		check(not FeelMath.dolphinCan(M, 1, 10, 60, 9), "too slow")
		check(not FeelMath.dolphinCan(M, 1, 50, 60, 0.1), "not twice at once")
		local x, y = FeelMath.dolphinLaunch(M, 1, 0, 60, 0)
		local _, y2 = FeelMath.dolphinLaunch(M, 1, 0, 60, 2)
		check(x > 60 and y == F.dolphin.up and y2 > y, "out along the swim, higher in a chain")
		local _, y9 = FeelMath.dolphinLaunch(M, 1, 0, 60, 99)
		check(y9 == F.dolphin.up + F.dolphin.chainAdd * F.dolphin.chainMax, "the chain has a top")
	end)

	test("Feel moves: the lamp-post swing (Acrobat) catches, swings 180 to 270 and flings", function()
		-- running along +z past a pole at the origin, 2 studs to its right
		local ok, r, way, start, w = FeelMath.poleCatch(M, 2, -2, 0, 0, 0, 30)
		check(ok and r >= F.pole.radius[1] and r <= F.pole.radius[2], "caught at its radius")
		check(w >= math.rad(F.pole.spinMin), "spins at least spinMin")
		check(not select(1, FeelMath.poleCatch(M, 9, 0, 0, 0, 0, 30)), "out of reach")
		check(not select(1, FeelMath.poleCatch(M, 2, 0, 0, 0, 0, 5)), "too slow")
		check(not select(1, FeelMath.poleCatch(M, 0, 2, 0, 0, 0, 30)), "already past it")
		-- the tangent at the catch carries on roughly the way the run went
		local _, _, tx, tz = FeelMath.polePoint(0, 0, r, start, way, 0)
		check(tz > 0.5, "the swing starts along the run (" .. tx .. ", " .. tz .. ")")
		check(not FeelMath.poleRelease(M, math.rad(90), false, 0, 0, tx, tz), "not before 180")
		check(
			FeelMath.poleRelease(M, math.rad(200), false, 0, 0, tx, tz),
			"letting go of Leap past 180 flings"
		)
		check(not FeelMath.poleRelease(M, math.rad(200), true, 0, 0, tx, tz), "holding on swings on")
		check(
			FeelMath.poleRelease(M, math.rad(200), true, tx, tz, tx, tz),
			"the stick along the way out flings"
		)
		check(FeelMath.poleRelease(M, math.rad(271), true, 0, 0, tx, tz), "never past 270")
		local fx, fy = FeelMath.poleFling(M, 1, 0, 30, M.mobility.acrobat.cap)
		check(fx > 30 and fy == F.pole.up, "flung out faster")
		check(select(1, FeelMath.poleFling(M, 1, 0, 500, 75)) == 75, "never past the Acrobat's cap")
		check(
			has("src/client/Controllers/CityProps.luau", "CollectionService:AddTag(p, POLE.tag)"),
			"lamp posts are tagged"
		)
		check(has("src/client/Fx/CityLife.luau", "Config.Move.feel.pole.tag"), "flag poles are tagged")
		for _, piece in F.pole.pieces do
			local found = false
			for _, def in Config.City.kit.props do
				if def.pieces[piece] then
					found = def.pieces[piece][3] == true -- it collides (and so can be queried)
				end
			end
			check(found or piece == "FlagPole", piece .. " is a real standing pole piece")
		end
	end)

	test(
		"Feel moves: the server's check never pulls a hero back for them (every pick, every rank)",
		function()
			local S = Config.Safety
			for _, pick in M.mobilityOrder do
				for r = 0, MoveRanks.max(M, pick) do
					local cfg = MoveRanks.config(M, pick, r)
					local cap = MoveMath.guardCap(cfg, { [pick] = true }, false, {})
					for what, v in FeelMath.speeds(cfg, pick) do
						check(
							v <= cap * cfg.tolerance,
							string.format("%s rank %d %s %.1f inside %.1f", pick, r, what, v, cap)
						)
						-- a steady run, then the move held for a whole second (longer than any of them lasts)
						local st = MoveCheck.new(0, 0, 0, 0)
						local x, t = 0, 0
						local run = FeelMath.runTop(cfg, pick)
						local fails = 0
						for _ = 1, 20 do
							t += 0.1
							x += run * 0.1
							local ok = MoveCheck.sample(st, x, 0, 0, t, cap, cfg, S)
							fails += if ok then 0 else 1
						end
						local y = 0
						for _ = 1, 10 do
							t += 0.1
							x += v * 0.1 * 0.8
							y += v * 0.1 * 0.6 -- up as well: the check counts climbing too
							local ok = MoveCheck.sample(st, x, y, 0, t, cap, cfg, S)
							fails += if ok then 0 else 1
						end
						check(
							fails == 0,
							string.format("%s rank %d: %s walks through MoveCheck", pick, r, what)
						)
					end
				end
			end
		end
	)

	test("Feel moves: the poses (HeroAnim modes, clips, MoveMode, transitions)", function()
		for i, m in FeelAnim.MODES do
			check(HeroAnim.modeIndex[m] ~= nil, m .. " is a HeroAnim mode")
			check(HeroAnim.modeIndex[m] == 21 + i, m .. " appended in order (after Barrel Roll)")
			local clip = HeroAnim.modeClip(m, 30, false, nil)
			check(clip == m and HeroAnim.CLIPS[clip] ~= nil, m .. " has its own pose")
		end
		check(Remotes.MoveMode.schema[1].max == #HeroAnim.MODES, "MoveMode takes every mode index")
		check(
			HeroAnim.transition("air", "feelRoll", 60, 30) == nil,
			"the roll is its own pose: no landing kneel"
		)
		check(HeroAnim.transition("feelRoll", "ground", 0, 20) == nil, "and stands up running")
		check(HeroAnim.transition("wallHop", "ground", 60, 0) ~= nil, "a kick-jump lands")
		-- clips clean: known joints, keys in time order inside the clip
		local joints = {}
		for _, j in { "fly" } do
			for name in HeroAnim.CLIPS[j].joints do
				joints[name] = true
			end
		end
		for _, extra in { "Root", "Waist", "Neck", "RightWrist", "LeftWrist", "RightAnkle", "LeftAnkle" } do
			joints[extra] = true
		end
		for name, clip in FeelAnim.CLIPS do
			for jn, keys in clip.joints do
				check(joints[jn] == true, name .. ": joint " .. jn)
				local last = -1
				for _, k in keys do
					check(
						#k == 5 and k[1] >= last and k[1] <= clip.dur + 1e-6,
						name .. " " .. jn .. " keys in order"
					)
					last = k[1]
				end
			end
		end
		check(
			has("src/shared/FeelAnim.luau", "PLACEHOLDER ANIMATION: code animation"),
			"labelled code animation"
		)
		check(
			has("src/client/Controllers/HeroAnimator.luau", "MoveController.feelPose"),
			"HeroAnimator shows the air poses"
		)
	end)

	test("Feel moves: wiring (controller, input words, effects, sounds)", function()
		local mc = src("src/client/Controllers/MoveController.luau")
		for _, m in { "powerSlide", "feelRoll", "feelVault", "poleSwing" } do
			check(string.find(mc, 'setMode("' .. m .. '")', 1, true) ~= nil, "MoveController sets " .. m)
		end
		for _, w in { '"ROLL"', '"KICK"', '"BOUNCE"', '"SWING"', '"JUMP"' } do
			check(string.find(mc, "H.leap = " .. w, 1, true) ~= nil, "the LEAP button says " .. w)
		end
		check(string.find(mc, "FeelMath.", 1, true) ~= nil, "the rules come from FeelMath")
		check(has("src/client/init.client.luau", "FeelFx.init()"), "FeelFx runs")
		local fx = src("src/client/Fx/FeelFx.luau")
		for id in string.gmatch(fx, 'AudioController.play%("([%w_]+)"') do
			check(Config.Audio.sounds[id] ~= nil, "sound row " .. id)
		end
		for _, id in { "feelBounce", "feelBouncePerfect" } do
			check(Config.Audio.sounds[id] ~= nil, "sound row " .. id)
		end
		for kind in string.gmatch(fx, 'FxLib.emit%("([%w_]+)"') do
			check(Config.Fx.lib.kinds[kind] ~= nil, "particle kind " .. kind)
		end
		check(string.find(fx, "PLACEHOLDER SOUND", 1, true) ~= nil, "the sounds are labelled placeholders")
		-- words are fixed UI words
		check(
			#F.bounce.words.chain == #F.bounce.up and F.bounce.words.perfect == "PERFECT!",
			"the bounce's words"
		)
		-- the Hud's touch DOWN button shows whenever labels.down is set (so SLIDE reaches phones)
		check(
			has("src/client/Ui/Hud.luau", "buttons.Down.button.Visible = labels.down ~= nil"),
			"touch DOWN shows SLIDE"
		)
	end)
end
