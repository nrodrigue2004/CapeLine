-- The Time path (Mystic, 2026-11-21; nate: "For mystic we can go dark, time, space, reality, soul." Time first).
-- Checked here:
--   * 8 original abilities numbered 153 to 160 on the Mystic (its fifth path, the 20th): a basic, 6 skills with 2
--     mods and a capstone, a super; every damaging move breaks buildings and ground; the super out-damages any
--     skill by far and wrecks the block when time starts again; the charge-up count stays in the spec's range
--   * Rewind (Shared.TimeRules): the trail, a teleport or scene change breaking it, the capped health, never less
--     than now, the PvP cap, the cooldown
--   * drag zones: robot shots crawl through Dilation Dome and hang in Zero Hour on the server (EnemySim), resume
--     after, and the device's drawn path (shotKeys) matches
--   * stasis banks (Frozen Moment, Zero Hour): store, release once, nothing outside the window
--   * PvP: a short hold on players (pvpCC) under the diminishing returns, a milder dome slow, robots-only banks
--     and rust, Borrowed Time never cuts a super
--   * the server wiring (TimeService, CombatService), every move's own look, cast clip, icon, sound; phones: the
--     grey is one ColorCorrection, every move sits in a tap slot, pieces through the effects budget
-- Called from tests/run.luau: require("./time_test")({ test = test, check = check, Config = Config })
-- ONLY="Time path" runs just these.

local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local AbilityRules = require("../src/shared/AbilityRules")
	local ProfileSchema = require("../src/shared/ProfileSchema")
	local CreatorRules = require("../src/shared/CreatorRules")
	local BuildingState = require("../src/shared/BuildingState")
	local FxPlan = require("../src/shared/FxPlan")
	local HeroAnim = require("../src/shared/HeroAnim")
	local SoundPick = require("../src/shared/SoundPick")
	local Remotes = require("../src/shared/Remotes")
	local AnalyticsSchema = require("../src/shared/AnalyticsSchema")
	local TimeRules = require("../src/shared/TimeRules")
	local EnemySim = require("../src/shared/EnemySim")
	local Status = require("../src/shared/Status")
	local CastPlan = require("../src/shared/CastPlan")
	local A = Config.Abilities
	local DS = Config.Destruction

	local function src(path: string): string
		return fs.readFile(path)
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end

	local TIME = {
		"SecondHand",
		"SkipAhead",
		"DilationDome",
		"FrozenMoment",
		"Rewind",
		"Quickening",
		"RustOfAges",
		"ZeroHour",
	}

	test("Time path: the Mystic's 5th, 8 original moves, numbers 153 to 160", function()
		check(A.sets[20] == "Time" and A.setName.Time == "Time", "the 20th path")
		check(table.find(Config.Classes.Mystic.paths, "Time") == 5, "the Mystic's fifth")
		check(AbilityRules.archetypeOf(Config, "Time") == "Mystic", "Time is the Mystic's")
		check(AbilityRules.pathReady(Config, "Time"), "playable")
		check(ProfileSchema.PATHS[20] == "Time", "saved by name, appended (no migration)")
		check(ProfileSchema.PATH_ARCH.Time == "Mystic", "its archetype in the save")
		check(CreatorRules.pickOk(Config, "Mystic", "Time", "hero", "flight"), "a Time hero can be made")
		check(CreatorRules.pickOk(Config, "Mystic", "Time", "villain", "speed"), "and a villain")
		check(Remotes.HeroLoadout.schema[2].max == #A.sets, "Hero.Loadout takes path 20")
		check(Remotes.HeroCreate.schema[4].max >= #Config.Classes.Mystic.paths, "Hero.Create takes the 5th")
		check(A.starter.Time ~= nil and #A.starter.Time == 2, "starter skills")
		check(Config.Enemies.EvilTwin.twin.paths.Time ~= nil, "the evil twin fights as Time")
		local slots = { basic = 0, skill = 0, super = 0 }
		for i, id in TIME do
			local row = A.list[id]
			check(row ~= nil and row.set == "Time" and row.num == 152 + i, id .. " is number " .. 152 + i)
			if row then
				slots[row.slot] += 1
				if row.slot ~= "basic" then
					check(row.mods and #row.mods == 2 and row.cap ~= nil, id .. " has 2 mods and a capstone")
					for r = 1, 5 do
						check(AbilityRules.effective(Config, id, r, 1) ~= nil, id .. " rank " .. r)
						check(
							AbilityRules.effective(Config, id, r, 2) ~= nil,
							id .. " rank " .. r .. " mod 2"
						)
					end
				end
				if (row.coeff or 0) > 0 then
					check(BuildingState.abilityStruct(DS, row) > 0, id .. " breaks buildings")
				end
				-- original names only: nothing from real shows, films or comics about stopping time
				local name = string.lower(row.name)
				for _, bad in
					{ "the world", "za warudo", "chrono", "doctor", "flash", "timestone", "infinity" }
				do
					check(string.find(name, bad, 1, true) == nil, id .. " is original")
				end
			end
		end
		check(slots.basic == 1 and slots.skill == 6 and slots.super == 1, "a basic, 6 skills, a super")
		check(A.list.SkipAhead.travel and A.list.SkipAhead.shape == "dash", "Skip Ahead is the travel power")
		check(
			A.list.SecondHand.echo ~= nil and A.list.SecondHand.echo > 0,
			"the basic strikes again (its echo)"
		)
		check(
			A.list.SecondHand.coeff * (1 + A.list.SecondHand.echo) <= 0.65,
			"and the pair stays a basic's damage"
		)
		check(A.list.SkipAhead.mods[2].set.echo ~= nil, "Afterimage: the skip's echo")
	end)

	test("Time path: the charge-up count stays in range (Rust of Ages charges, Crush gave it up)", function()
		local n, mine = 0, 0
		for _, row in A.list do
			if row.charge then
				n += 1
				if row.set == "Time" then
					mine += 1
				end
			end
		end
		check(n >= 22 and n <= #Config.Abilities.sets + 5, string.format("about 24 (%d)", n))
		check(mine == 1 and A.list.RustOfAges.charge ~= nil, "Time's one charge-up power")
		check(A.list.Crush.charge == nil and A.list.Repulse.charge ~= nil, "Gravity keeps Repulse")
	end)

	test("Time path: Rewind goes back along a trail that breaks at teleports, with capped health", function()
		local tr = TimeRules.newTrail(5, 60)
		local key = TimeRules.keyOf(nil, nil)
		for k = 0, 20 do
			TimeRules.push(tr, k * 0.2, k, 0, 0, 1000 - k * 30, key)
		end
		check(#tr.list <= 26, "only a few seconds kept")
		local s = TimeRules.pick(tr, 4, 3, key, 0.6)
		check(s ~= nil and math.abs(s.t - 1) < 1e-6, "three seconds back")
		-- a teleport breaks it
		TimeRules.push(tr, 4.2, 500, 0, 0, 400, key)
		check(TimeRules.pick(tr, 4.2, 3, key, 0.6) == nil, "nothing to go back to across a teleport")
		TimeRules.push(tr, 4.4, 501, 0, 0, 400, key)
		TimeRules.push(tr, 5, 505, 0, 0, 400, key)
		local s2 = TimeRules.pick(tr, 5, 3, key, 0.6)
		check(s2 ~= nil and s2.x == 500, "as far back as there is since")
		-- a new scene or phase breaks it too
		TimeRules.push(tr, 5.2, 506, 0, 0, 400, TimeRules.keyOf("mission", -3))
		check(#tr.list == 1, "a new scene starts a new trail")
		-- health: what it had, at most cap x max above now, never less than now
		check(TimeRules.rewindHealth(300, 900, 1000, 0.3) == 600, "capped at +30%")
		check(TimeRules.rewindHealth(300, 450, 1000, 0.3) == 450, "what it had")
		check(TimeRules.rewindHealth(800, 300, 1000, 0.3) == 800, "never lowers health")
		check(TimeRules.rewindHealth(950, 1000, 1000, 0.3) == 1000, "never over max")
		local rw = A.list.Rewind
		check(rw.rewind >= 2 and rw.rewind <= 4, "a few seconds back")
		check(rw.rewindHeal <= 0.3 and rw.pvpRewindHeal < rw.rewindHeal, "a capped heal, lower in PvP")
		local cap = AbilityRules.effective(Config, "Rewind", 3, 2)
		check(cap.rewindHeal <= 0.4, "Mended Hour stays under 40%")
		check(rw.cd >= 15, "on a real cooldown")
		local ts = "src/server/Services/TimeService.luau"
		check(has(ts, "CombatService.rewindHook = TimeService.rewind"), "the hook")
		check(
			has(ts, "MoveGuard.reset(hero)") and has(ts, 'Net.fire("MoveCorrect"'),
			"the server moves the body"
		)
		check(has(ts, "FlagService.flagged(hero)"), "the PvP cap")
		check(has(ts, "TimeRules.clear(trail)"), "a rewind cannot chain further back")
		check(has("src/server/init.server.luau", 'boot("TimeService", TimeService.init)'), "booted")
		check(
			has("src/server/Services/CombatService.luau", "nothing to go back to yet"),
			"no trail: the cooldown comes back"
		)
		check(
			AnalyticsSchema.EVENTS.time_rewind ~= nil and Config.Analytics.lowPriority.time_rewind,
			"analytics"
		)
	end)

	test("Time path: shots crawl through a dome and hang in a stop, then fly on", function()
		local function simWith(mult: number?, untilT: number?)
			local sim = EnemySim.new(Config, {
				heightAt = function()
					return 0
				end,
			})
			if mult then
				EnemySim.addDrag(sim, 0, 20, 0, 20, untilT or 100, mult, nil)
			end
			table.insert(sim.shots, {
				x = -30,
				y = 20,
				z = 0,
				vx = 60,
				vy = 0,
				vz = 0,
				life = 3,
				damage = 1,
				enemyId = 1,
				radius = 1,
			})
			return sim
		end
		local free, slow, stop = simWith(nil), simWith(0.2), simWith(0, 1.5)
		local t = 0
		while t < 1 do
			t += 0.05
			EnemySim.step(free, t, {})
			EnemySim.step(slow, t, {})
			EnemySim.step(stop, t, {})
		end
		local fx, sx, zx = free.shots[1].x, slow.shots[1].x, stop.shots[1].x
		check(fx > 25, "a free shot flies on (" .. fx .. ")")
		check(sx < fx - 20 and sx > -20, "a dome's shot crawls (" .. sx .. ")")
		check(math.abs(zx - -20) < 3.5, "a stop holds it at the edge (" .. zx .. ")")
		while t < 2.2 do
			t += 0.05
			EnemySim.step(stop, t, {})
		end
		check(stop.shots[1] and stop.shots[1].x > zx + 20, "and it flies on when time starts again")
		-- the device draws the same: keys slow inside, a wait in a stop
		local zones = { { x = 0, y = 20, z = 0, r = 20, untilT = 1.5, mult = 0 } }
		local keys = TimeRules.shotKeys(zones, -30, 20, 0, 60, 0, 0, 1, 0, 0.05, 8)
		check(#keys >= 3 and #keys <= 8, "a few keys")
		local last = keys[#keys]
		check(last[1] > 1.4, "it takes longer than its flying time (it waited)")
		check(math.abs(last[2] - 30) < 2, "and still goes its whole way")
		check(#TimeRules.shotKeys({}, 0, 0, 0, 1, 0, 0, 1, 0) == 2, "no zone: straight")
		-- a private run's zone only holds its own key's shots
		check(
			TimeRules.dragAt(
				{ { x = 0, y = 0, z = 0, r = 5, untilT = 9, mult = 0, solo = -4 } },
				0,
				0,
				0,
				1,
				nil
			) == 1,
			"keys"
		)
		local cs = "src/server/Services/CombatService.luau"
		check(has(cs, "EnemyService.addDrag("), "fields with drag add a zone")
		check(has("src/client/Fx/CombatFx.luau", "TimeFx.shotKeys(pos, vel, life)"), "devices draw it")
		check(A.list.DilationDome.drag > 0 and A.list.DilationDome.drag < 0.5, "the dome slows")
		check(A.list.ZeroHour.drag == 0, "the stop stops")
	end)

	test("Time path: frozen moments bank hits and release them once", function()
		local banks = {}
		local _, made = TimeRules.bankOpen(banks, 7, 1, 0.5, 10)
		check(made, "a new bank")
		TimeRules.bankHit(banks, 7, 100, 5)
		TimeRules.bankHit(banks, 7, 60, 9)
		TimeRules.bankHit(banks, 7, 999, 11) -- after the window
		TimeRules.bankHit(banks, 8, 50, 5) -- not frozen
		local _, again = TimeRules.bankOpen(banks, 7, 1, 0.4, 12)
		check(not again and banks[7].untilT == 12 and banks[7].share == 0.5, "extends, never weakens")
		local out = TimeRules.bankRelease(banks, 7)
		check(out == 80, "its share of what it stored (" .. out .. ")")
		check(TimeRules.bankRelease(banks, 7) == 0, "released once")
		local fm = A.list.FrozenMoment
		check(fm.status == "stun" and fm.stasis > 0 and fm.stasisCoeff > 0, "Frozen Moment freezes and banks")
		local cs = "src/server/Services/CombatService.luau"
		check(has(cs, "TimeRules.bankHit(banks, cand.id"), "every hit on a frozen robot is stored")
		check(has(cs, "if id > PVP_BASE then"), "robots only")
		check(has(cs, "rusted[cand.id]"), "rust weakens robots")
	end)

	test("Time path: fair in PvP (short holds, diminishing returns, milder slows)", function()
		for _, id in { "FrozenMoment", "ZeroHour" } do
			local row = A.list[id]
			check(row.pvpCC ~= nil and row.pvpCC <= 1, id .. " holds a player at most a second")
		end
		check(A.list.DilationDome.pvpSlow > A.list.DilationDome.slow, "the dome's slow is milder on players")
		-- a stop's stun ticks on a player land once, then the diminishing returns' immunity
		local book = Status.new()
		local first = Status.apply(book, "stun", 0.7, 0, { pvp = true })
		local second = Status.apply(book, "stun", 0.7, 0.5, { pvp = true })
		check(first > 0 and second == 0, "a player is stopped once per stop")
		local tick = CastPlan.tickEff(A.list.ZeroHour, { coeff = 0.3, tick = 0.5 })
		check(tick.pvpCC == A.list.ZeroHour.pvpCC, "field ticks carry the PvP hold")
		local cs = "src/server/Services/CombatService.luau"
		check(has(cs, "dur = math.min(dur, eff.pvpCC)"), "the server caps it")
		check(has(cs, "eff.pvpSlow or eff.slow"), "and the slow")
		check(has(cs, 'row.slot == "skill" and not row.weapon'), "Borrowed Time never cuts a super")
		check(A.list.Quickening.cap.set.cdCut <= 3, "a small cut")
	end)

	test("Time path: Zero Hour is crazy damage and destruction when time starts again", function()
		local sup = AbilityRules.effective(Config, "ZeroHour", 1)
		local total = sup.coeff * (sup.duration / sup.tick) + (sup.endCoeff or 0)
		local best = 0
		for _, id in TIME do
			if A.list[id].slot == "skill" then
				local e = AbilityRules.effective(Config, id, 1)
				best = math.max(best, (e.coeff or 0) + (e.stasisCoeff or 0) + (e.endCoeff or 0))
			end
		end
		check(total > best * 3, string.format("out-damages any skill by far (%.1f vs %.1f)", total, best))
		check(
			BuildingState.abilityStruct(DS, A.list.ZeroHour) >= DS.superStruct * (DS.superStructMult or 1),
			"a super's destruction"
		)
		check(
			A.list.ZeroHour.structAtEnd and A.list.ZeroHour.endStatus == "knockup",
			"it all lands at the end"
		)
		check(A.list.ZeroHour.selfBuff == "speed", "the hero moves freely")
		local cs = "src/server/Services/CombatService.luau"
		check(has(cs, "and not eff.structAtEnd then"), "nothing breaks while time is stopped")
		check(has(cs, "local endBlast = eff.structAtEnd or"), "the block breaks as time starts") -- (polish pass 3: any end blast)
		check(has(cs, "releaseBank(hero, eff, f.num, id, r)"), "the banked hits land with it")
		check(A.list.RustOfAges.structDmg >= 1000, "Rust of Ages crumbles walls")
	end)

	test("Time path: every move looks, moves, sounds and shows as its own", function()
		local M = Config.FxMoves
		local F = Config.Fx
		local cfx = src("src/client/Fx/CombatFx.luau")
		local afx = src("src/client/Fx/AbilityFx.luau")
		local flairs, hits = {}, {}
		for _, id in TIME do
			local r = M.moves[id]
			check(r ~= nil, id .. " has an effect recipe")
			if r then
				check(not flairs[r.flair] and not hits[r.hit], id .. " flair and hit are its own")
				flairs[r.flair], hits[r.hit] = true, true
			end
		end
		local p = F.paths.Time
		check(
			p and p.piece == "cog" and p.mark == "clockface" and p.super.look == "zerohour",
			"the path look"
		)
		for _, other in { "Pulse", "Mind", "Spirit", "Light" } do
			check(
				p.cast ~= F.paths[other].cast and p.mark ~= F.paths[other].mark,
				"not " .. other .. "'s look"
			)
		end
		check(F.lib.setElement.Time == "chrono" and F.lib.elements.chrono ~= nil, "its own particles")
		check(F.lib.kinds.sand ~= nil and F.lib.kinds.chime ~= nil, "sand and chimes")
		check(F.words.Time and #F.words.Time == 3, "Comic words")
		for _, name in { "dial", "freeze", "rewind", "haste", "rust" } do
			check(table.find(FxPlan.CASTS, name) ~= nil, name .. " is a cast")
			check(
				string.find(cfx, "CAST." .. name .. " = function", 1, true) ~= nil,
				"CombatFx draws CAST." .. name
			)
		end
		check(string.find(cfx, "SUPER.zerohour = function", 1, true) ~= nil, "the stopped clock")
		check(string.find(cfx, "MARK.clockface = function", 1, true) ~= nil, "clock marks")
		check(string.find(cfx, "HEAD.clockhand = function", 1, true) ~= nil, "clock-hand darts")
		check(string.find(cfx, "PIECE.cog = function", 1, true) ~= nil, "gear pieces")
		for _, name in
			{
				"TRAIL.ticks",
				"TRAIL.ghost",
				"HIT.clock",
				"HIT.ripple",
				"HIT.gears",
				"HIT.stillframe",
				"HIT.sand",
				"HIT.rust",
				"FLAIR.hourglass",
				"FLAIR.gears",
				"SCREEN.grey",
			}
		do
			check(string.find(afx, name .. " = function", 1, true) ~= nil, "AbilityFx draws " .. name)
		end
		-- phones: the grey is one ColorCorrection (no recolouring of the world), and everyone inside a stop sees it
		check(string.find(afx, 'Instance.new("ColorCorrectionEffect")', 1, true) ~= nil, "a cheap grey")
		local tfx = src("src/client/Fx/TimeFx.luau")
		check(string.find(tfx, "AbilityFx.grey(", 1, true) ~= nil, "others inside go grey")
		check(string.find(tfx, "FxLib.pieces(", 1, true) ~= nil, "pieces through the effects budget")
		check(string.find(tfx, "PLACEHOLDER ART", 1, true) ~= nil, "placeholder art is labelled")
		check(
			has("src/client/Controllers/CombatClient.luau", "TimeFx.result(row, r, K.CAST, K.END)"),
			"hooked"
		)
		-- cast animations
		local seen = {}
		for _, id in TIME do
			local row = A.list[id]
			local clip = HeroAnim.castClip(row, nil, 1)
			check(HeroAnim.CLIPS[clip] ~= nil, id .. " plays " .. clip)
			if row.slot ~= "basic" then
				check(HeroAnim.ABILITY_CLIPS[id] ~= nil, id .. " has its own cast clip")
				check(not seen[clip], id .. " does not share " .. clip)
				seen[clip] = true
			end
		end
		check(HeroAnim.BASIC_CLIPS.Time and #HeroAnim.BASIC_CLIPS.Time == 2, "a left and right tick flick")
		-- icons: sheet 11 (uploaded; the Space and Soul rework's sheet 12 comes after it)
		for _, id in TIME do
			local ic = Config.Icons.ability[id]
			check(ic ~= nil and ic[1] == 11, id .. " is on the new sheet 11")
		end
		check(Config.Icons.sheets[11].file == "icons_11.png", "sheet 11")
		-- sounds (PLACEHOLDER SOUND until its own recordings)
		for _, m in { "cast", "super", "hit", "charge" } do
			check(
				SoundPick.resolve(Config, Config.Audio.paths.Time[m]) ~= nil,
				"Time " .. m .. " sound plays"
			)
		end
		-- nothing needs a keyboard: ordinary slots (tap buttons on phones)
		for _, id in TIME do
			local row = A.list[id]
			check(row.slot == "basic" or row.slot == "skill" or row.slot == "super", id .. " sits in a slot")
		end
	end)
end
