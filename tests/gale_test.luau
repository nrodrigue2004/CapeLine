-- The Gale path (Elemental, id Gale, 2026-11-23; Update 2: "a new power set each season"): wind and air, mint-white
-- streaks and curls (never Frost's snow, Tide's water or Space's stars). The Elemental's tenth path, the 28th set,
-- and the first a Hero Pass FREE tier unlocks (season 2 "Riptide", tier 11; never the paid track: nothing sold
-- changes stats). Checked here:
--   * 8 original abilities numbered 217 to 224: gust bolts, Jet Stream's ride, Calm Eye's cyclone you stand in,
--     Updraft's throw up, Pressure Front's push (its one charge-up), Low Pressure's pull, Fair Wind, and Howling
--     Funnel, a travelling tornado that carries the street's cars and props and drops them where it dies
--   * the pass gate: Config.Pass, PassRules (give, ownedPaths, label), AbilityRules (pathOwned, setUnlocked, canRank,
--     validate), the save's pass.paths, CreatorService, HeroService and the screens
--   * Shared.GaleRules: the swirl, the drift, the debris spiral, the carry cap
--   * the server wiring (CombatService drifts, swirls and carries; ThrowService drops at the end), PvP caps
--   * every move's own look, cast clip, icon (its own sheet, 22) and sound row; phones: caps per preset, ten
--     Elemental tabs at the tap minimum
-- Called from tests/run.luau: require("./gale_test")({ test = test, check = check, Config = Config })
-- ONLY="Gale path" runs just these.

local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local AbilityRules = require("../src/shared/AbilityRules")
	local ProfileSchema = require("../src/shared/ProfileSchema")
	local BuildingState = require("../src/shared/BuildingState")
	local ChargeRules = require("../src/shared/ChargeRules")
	local PassRules = require("../src/shared/PassRules")
	local FxPlan = require("../src/shared/FxPlan")
	local HeroAnim = require("../src/shared/HeroAnim")
	local SoundPick = require("../src/shared/SoundPick")
	local Remotes = require("../src/shared/Remotes")
	local AnalyticsSchema = require("../src/shared/AnalyticsSchema")
	local GaleRules = require("../src/shared/GaleRules")
	local A = Config.Abilities
	local DS = Config.Destruction

	local function src(path: string): string
		return fs.readFile(path)
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end
	local function near(a: number, b: number): boolean
		return math.abs(a - b) < 1e-6
	end

	local GALE = {
		"GustDart",
		"JetStream",
		"CalmEye",
		"Updraft",
		"PressureFront",
		"LowPressure",
		"FairWind",
		"HowlingFunnel",
	}

	test("Gale path: the Elemental's 10th, 8 original moves, numbers 217 to 224", function()
		local at = table.find(A.sets, "Gale")
		check(
			at ~= nil and at == #A.sets and at == 28 and A.setName.Gale == "Gale",
			"the 28th path, shown as Gale"
		)
		check(table.find(Config.Classes.Elemental.paths, "Gale") == 10, "the Elemental's tenth")
		check(AbilityRules.archetypeOf(Config, "Gale") == "Elemental", "Gale is the Elemental's")
		check(AbilityRules.pathReady(Config, "Gale"), "playable")
		check(ProfileSchema.PATHS[at :: number] == "Gale", "saved by name, appended (no migration)")
		check(ProfileSchema.PATH_ARCH.Gale == "Elemental", "its archetype in the save")
		check(Remotes.HeroLoadout.schema[2].max == #A.sets, "Hero.Loadout takes every path")
		check(Remotes.HeroCreate.schema[4].max >= 10, "Hero.Create takes the 10th")
		check(A.starter.Gale ~= nil and #A.starter.Gale == 2, "starter skills")
		check(Config.Enemies.EvilTwin.twin.paths.Gale ~= nil, "the evil twin fights as Gale")
		local slots = { basic = 0, skill = 0, super = 0 }
		for i, id in GALE do
			local row = A.list[id]
			check(row ~= nil and row.set == "Gale" and row.num == 216 + i, id .. " is number " .. 216 + i)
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
					check(BuildingState.abilityStruct(DS, row) > 0, id .. " breaks buildings and ground")
				end
				-- original names only: nothing from real shows, films or comics about wind
				local name = string.lower(row.name)
				for _, bad in
					{ "storm", "aang", "airbender", "red tornado", "whirlwind", "typhoon", "rasengan" }
				do
					check(string.find(name, bad, 1, true) == nil, id .. " is original")
				end
			end
		end
		check(slots.basic == 1 and slots.skill == 6 and slots.super == 1, "a basic, 6 skills, a super")
		check(A.list.GustDart.shape == "bolt", "Gust Dart is a bolt")
		check(A.list.JetStream.travel and A.list.JetStream.shape == "ride", "Jet Stream is the travel ride")
		check(
			A.list.CalmEye.shape == "field" and A.list.CalmEye.swirl ~= nil,
			"Calm Eye is a cyclone you stand in"
		)
		check(A.list.Updraft.status == "knockup", "Updraft throws robots up")
		check(
			A.list.PressureFront.shape == "line"
				and A.list.PressureFront.status == "knockback"
				and (A.list.PressureFront.knock or 0) > 0,
			"a pushing wall"
		)
		check(A.list.LowPressure.status == "pull", "Low Pressure pulls in")
		local seen = {}
		for _, id in A.order do
			local n = A.list[id].num
			check(not seen[n], "number " .. n .. " once")
			seen[n] = true
		end
	end)

	test("Gale path: a FREE Hero Pass tier unlocks it, never the paid track", function()
		check(A.passPaths and A.passPaths.Gale == 2, "Gale is season 2's pass path")
		local S2 = Config.Pass.seasons[2]
		local free, paid = 0, 0
		for tier = 1, Config.Pass.tiers do
			local f, p = S2.free[tier], S2.paid[tier]
			if f and f.kind == "path" and f.v == "Gale" then
				free += 1
			end
			if p and p.kind == "path" then
				paid += 1
			end
		end
		check(free == 1 and paid == 0, "on one free tier, never paid")
		for si, d in Config.Pass.seasons do
			for _, track in { "paid" } do
				for _, r in d[track] do
					check(not (r and r.kind == "path"), "season " .. si .. " sells no path")
				end
			end
		end
		-- the save: a bit per path, appended without a version bump; repair keeps it sane
		local p = ProfileSchema.default()
		check(type(p.pass.paths) == "table" and #p.pass.paths == 2, "pass.paths in a new save")
		check(next(PassRules.ownedPaths(Config, p)) == nil, "nothing owned at first")
		check(
			not AbilityRules.pathOwned(Config, "Gale", PassRules.ownedPaths(Config, p)),
			"Gale is not owned"
		)
		check(AbilityRules.pathOwned(Config, "Energy", nil), "every other path is always owned")
		check(PassRules.give(Config, p, { kind = "path", v = "Gale" }), "claiming gives it")
		check(not PassRules.give(Config, p, { kind = "path", v = "Gale" }), "once")
		check(not PassRules.give(Config, p, { kind = "path", v = "Energy" }), "only a pass path")
		local owned = PassRules.ownedPaths(Config, p)
		check(owned.Gale == true and AbilityRules.pathOwned(Config, "Gale", owned), "owned for good")
		check(PassRules.label(Config, { kind = "path", v = "Gale" }) == "Power path: Gale", "its label")
		local bad = ProfileSchema.default()
		bad.pass.paths = { "x", -3 }
		local fixed = ProfileSchema.load(bad)
		check(type(fixed.pass.paths[1]) == "number" and fixed.pass.paths[2] >= 0, "repair fixes it")
		local old = ProfileSchema.default()
		old.pass.paths = nil
		check(#ProfileSchema.load(old).pass.paths == 2, "an older save gets it without a migration")
		local kept = ProfileSchema.load(p)
		check(PassRules.ownedPaths(Config, kept).Gale == true, "a claimed path survives a save and load")
		-- borrowing: not before it is claimed, even at a high level; a Gale hero's own path is always open
		check(not AbilityRules.setUnlocked(Config, 60, "Gale", "Volt", {}), "not borrowed unclaimed")
		check(AbilityRules.setUnlocked(Config, 60, "Gale", "Volt", owned), "borrowed once claimed")
		check(AbilityRules.setUnlocked(Config, 1, "Gale", "Gale", {}), "a Gale hero's main path")
		local hero =
			{ level = 60, startSet = "Volt", ranks = {}, credits = 10 ^ 7, bonusPoints = 100, paths = {} }
		local ok, why = AbilityRules.canRank(Config, hero, "Updraft", true)
		check(not ok and why == "pass path", "no ranks in an unclaimed pass path (" .. tostring(why) .. ")")
		hero.paths = owned
		ok, why = AbilityRules.canRank(Config, hero, "Updraft", true)
		check(ok, "ranks once claimed (" .. tostring(why) .. ")")
		hero.paths = {}
		hero.ranks.Updraft = 1
		local okL, whyL = AbilityRules.validate(Config, hero, { set = "Volt", skills = { "Updraft" } })
		check(not okL and whyL == "pass path", "not in a loadout unclaimed (" .. tostring(whyL) .. ")")
		-- the Test Lab (Studio) offers it to borrow only once claimed (Dev passpaths 1)
		local LabRules = require("../src/shared/LabRules")
		check(table.find(LabRules.borrowPaths(Config, "Energy"), "Gale") == nil, "the Lab hides it unclaimed")
		check(
			table.find(LabRules.borrowPaths(Config, "Energy", owned), "Gale") ~= nil,
			"and offers it claimed"
		)
		-- the server and the screens
		check(
			has("src/server/Services/CreatorService.luau", '"pass path"'),
			"Hero.Create refuses it unclaimed"
		)
		check(
			has("src/server/Services/HeroService.luau", "PassRules.ownedPaths("),
			"the hero knows its paths"
		)
		check(
			has("src/server/Services/PassService.luau", "PassRules.ownedPaths("),
			"a claim opens it at once"
		)
		check(has("src/client/Ui/LoadoutScreen.luau", '["pass path"]'), "the Powers screen says why")
		check(has("src/client/Ui/CreatorScreen.luau", "HERO PASS"), "the creator shows it as a pass path")
		check(has("src/server/Services/DevService.luau", "passpaths"), "a Studio switch to test it")
	end)

	test("Gale path: one charge-up (Pressure Front), nothing gave one up, the cap is paths + 5", function()
		local n, mine = 0, 0
		local per = {}
		for _, row in A.list do
			if row.charge then
				n += 1
				per[row.set] = (per[row.set] or 0) + 1
				if row.set == "Gale" then
					mine += 1
				end
			end
		end
		check(n <= #A.sets + 5, string.format("at most paths + 5 (%d)", n))
		check(mine == 1 and A.list.PressureFront.charge ~= nil, "Gale's one charge-up power")
		for set, k in per do
			check(k <= 2, set .. " has 1 or 2 charge-ups")
		end
		check(A.list.EnergyLance.charge ~= nil and A.list.RepelWave.charge ~= nil, "the others keep theirs")
		check(ChargeRules.power(A.list.PressureFront), "it charges as a power")
		local eff = AbilityRules.effective(Config, "PressureFront", 1)
		local base = eff.coeff
		ChargeRules.apply(Config.Combat, eff, 1)
		check(eff.coeff > base, "a full charge hits harder")
	end)

	test("Gale path: Howling Funnel does crazy damage, travels and wrecks the block", function()
		local sup = A.list.HowlingFunnel
		check(sup.slot == "super" and sup.shape == "field", "a field super")
		local total = sup.coeff * (sup.duration / sup.tick) + (sup.endCoeff or 0)
		local best = 0
		for _, id in GALE do
			if A.list[id].slot == "skill" then
				local e = AbilityRules.effective(Config, id, 1)
				local ticks = if e.tick and e.duration then e.duration / e.tick else 1
				best = math.max(best, (e.coeff or 0) * ticks + (e.endCoeff or 0))
			end
		end
		check(total > best * 2, string.format("out-damages any skill by far (%.1f vs %.1f)", total, best))
		check(
			BuildingState.abilityStruct(DS, sup) >= DS.superStruct * (DS.superStructMult or 1),
			"a super's destruction"
		)
		check(
			sup.structAtEnd and (sup.tickStruct or 0) > 0,
			"it tears the street as it goes, the block at the end"
		)
		check(
			sup.drift > 0 and sup.driftMax >= sup.drift and sup.driftMax <= sup.range,
			"it travels, not too far"
		)
		check(
			(sup.vortex or 0) > 0 and sup.vortex <= Config.Combat.magnet.vortexMax,
			"it carries a few things"
		)
		check(sup.pvpCC ~= nil and sup.pvpCC <= 1, "a player is held only a short while")
		local base = AbilityRules.effective(Config, "HowlingFunnel", 5, 1)
		local cap = AbilityRules.effective(Config, "HowlingFunnel", 5, 1, { sup.cap })
		check((cap.endCoeff or 0) > (base.endCoeff or 0), "Category Five's collapse hits harder")
		check(A.list.PressureFront.structDmg >= 1000, "the front breaks walls")
		check(A.list.LowPressure.structDmg >= 1000, "the air rushing back breaks walls")
	end)

	test("Gale path: GaleRules (swirl, drift, spiral, carry)", function()
		local fx, fz = GaleRules.flat(3, 4)
		check(near(fx, 0.6) and near(fz, 0.8), "flat unit")
		local zx, zz = GaleRules.flat(0, 0)
		check(zx == 0 and zz == -1, "straight ahead when there is none")
		-- the swirl: all round (a quarter turn from outward), all out, and in between still unit
		local sx, sz = GaleRules.swirlDir(0, 0, 10, 0, 0)
		check(near(sx, 0) and near(sz, -1), "all round: a quarter turn")
		local ox, oz = GaleRules.swirlDir(0, 0, 10, 0, 1)
		check(near(ox, 1) and near(oz, 0), "all out: straight away")
		local mx, mz = GaleRules.swirlDir(0, 0, 10, 0, A.list.CalmEye.swirl)
		check(near(mx * mx + mz * mz, 1) and mx > 0 and mz < 0, "Calm Eye: round and out")
		local cx, cz = GaleRules.swirlDir(5, 5, 5, 5, 0.5)
		check(near(cx * cx + cz * cz, 1), "a robot at the centre still goes somewhere")
		-- the drift: never back, never past maxDist
		check(GaleRules.driftDist(9, 36, -1) == 0, "never back")
		check(GaleRules.driftDist(9, 36, 2) == 18, "speed x time")
		check(GaleRules.driftDist(9, 36, 10) == 36, "never past maxDist")
		local ax, az = GaleRules.driftAt(10, 20, 0, -2, 9, 36, 1)
		check(near(ax, 10) and near(az, 11), "down the flat aim")
		local row = A.list.HowlingFunnel
		local ex, ez = GaleRules.driftEnd(0, 0, 1, 0, row.drift, row.driftMax, row.duration)
		check(near(ex, math.min(row.drift * row.duration, row.driftMax)) and near(ez, 0), "where it dies")
		-- the debris spiral: low and tight to high and wide, inside the funnel
		local _, y1 = GaleRules.orbitSpot(1, 6, 10, 40, 0, 1.2)
		local x6, y6, z6 = GaleRules.orbitSpot(6, 6, 10, 40, 0, 1.2)
		check(y6 > y1, "the last piece flies highest")
		check(math.sqrt(x6 * x6 + z6 * z6) <= 10 + 1e-6, "inside the funnel's radius")
		local a1, _, b1 = GaleRules.orbitSpot(3, 6, 10, 40, 0, 1.2)
		local a2, _, b2 = GaleRules.orbitSpot(3, 6, 10, 40, 0.2, 1.2)
		check(not (near(a1, a2) and near(b1, b2)), "it turns with time")
		local _, yOne = GaleRules.orbitSpot(1, 1, 10, 40, 0, 1.2)
		check(yOne == yOne, "one piece is fine")
		check(GaleRules.carryCount(5, 8) == 5 and GaleRules.carryCount(12, 8) == 8, "never past the cap")
		check(GaleRules.carryCount(nil, 8) == 0 and GaleRules.carryCount(3.7, 8) == 3, "whole things only")
	end)

	test("Gale path: the server wiring (drift, swirl, carry, PvP, analytics)", function()
		local cs = src("src/server/Services/CombatService.luau")
		for _, needle in
			{
				'require(Shared:WaitForChild("GaleRules"))',
				"GaleRules.driftEnd(pos.X, pos.Z, dx, dz, eff.drift",
				"GaleRules.driftAt(d.sx, d.sz, d.dx, d.dz, f.eff.drift",
				"GaleRules.swirlDir(f.pos.X, f.pos.Z, c.x, c.z, eff.swirl)",
				"GaleRules.carryCount(eff.vortex, C.magnet.vortexMax)",
				'"gale_carry"',
			}
		do
			check(string.find(cs, needle, 1, true) ~= nil, "CombatService: " .. needle)
		end
		local ts = src("src/server/Services/ThrowService.luau")
		check(
			string.find(ts, "local drop = landAt or center", 1, true) ~= nil,
			"ThrowService drops at the end"
		)
		check(
			AnalyticsSchema.EVENTS.gale_carry ~= nil and Config.Analytics.lowPriority.gale_carry,
			"analytics, low priority"
		)
		for _, id in GALE do
			local row = A.list[id]
			if row.slot ~= "basic" and (row.status or row.knock or row.endStatus) then
				check(row.pvpCC ~= nil and row.pvpCC <= 1, id .. "'s hold on a player is short")
			end
		end
	end)

	test("Gale path: every move looks, moves, sounds and shows as its own", function()
		local M = Config.FxMoves
		local F = Config.Fx
		local cfx = src("src/client/Fx/CombatFx.luau")
		local afx = src("src/client/Fx/AbilityFx.luau")
		local flairs, hits, trails = {}, {}, {}
		for _, id in GALE do
			local r = M.moves[id]
			check(r ~= nil, id .. " has an effect recipe")
			if r then
				check(not flairs[r.flair] and not hits[r.hit], id .. " flair and hit are its own")
				flairs[r.flair], hits[r.hit] = true, true
				if r.trail then
					check(not trails[r.trail], id .. " trail is its own")
					trails[r.trail] = true
				end
			end
		end
		local p = F.paths.Gale
		check(
			p and p.piece == "gustcurl" and p.mark == "gustburst" and p.super.look == "galefunnel",
			"the path look"
		)
		for _, other in { "Frost", "Tide", "Space", "Nature", "Energy", "Sound", "Supersonic", "Storm" } do
			local o = F.paths[other]
			if o then
				check(
					p.cast ~= o.cast and p.mark ~= o.mark and p.head ~= o.head and p.piece ~= o.piece,
					"not " .. other .. "'s look"
				)
			end
		end
		local mine = A.setColor.Gale
		for other, c in A.setColor do
			if other ~= "Gale" then
				local d = math.abs(c[1] - mine[1]) + math.abs(c[2] - mine[2]) + math.abs(c[3] - mine[3])
				check(d > 40, "its colour is not " .. other .. "'s (" .. d .. ")")
			end
		end
		check(F.lib.setElement.Gale == "aero" and F.lib.elements.aero ~= nil, "its own particles")
		check(F.lib.kinds.windstreak ~= nil and F.lib.kinds.swirlmote ~= nil, "wind streaks and swirl motes")
		check(F.words.Gale and #F.words.Gale == 3, "Comic words")
		for _, name in { "windgather", "eyeform", "pressurebuild", "vacuumdraw" } do
			check(table.find(FxPlan.CASTS, name) ~= nil, name .. " is a cast")
			check(
				string.find(cfx, "CAST." .. name .. " = function", 1, true) ~= nil,
				"CombatFx draws CAST." .. name
			)
		end
		for _, name in
			{ "SUPER.galefunnel", "MARK.gustburst", "HEAD.airdart", "PIECE.gustcurl", "DASH.windwake" }
		do
			check(string.find(cfx, name .. " = function", 1, true) ~= nil, "CombatFx draws " .. name)
		end
		check(string.find(cfx, 'set == "Gale"', 1, true) ~= nil, "Jet Stream's own ride look")
		for _, id in GALE do
			local r = M.moves[id]
			for _, name in { "HIT." .. r.hit, "FLAIR." .. r.flair } do
				check(string.find(afx, name .. " = function", 1, true) ~= nil, "AbilityFx draws " .. name)
			end
			if r.trail then
				check(
					string.find(afx, "TRAIL." .. r.trail .. " = function", 1, true) ~= nil,
					"draws its trail"
				)
			end
		end
		check(string.find(afx, "SCREEN.skyhowl = function", 1, true) ~= nil, "the funnel's screen")
		-- the path's own moments: capped per preset, shakes through the camera, hit-stop through CombatClient
		local gfx = src("src/client/Fx/GaleFx.luau")
		check(string.find(gfx, "CameraController.shake(", 1, true) ~= nil, "shakes through the camera")
		check(string.find(gfx, "QualityController.name", 1, true) ~= nil, "capped per preset")
		check(string.find(gfx, "FxLib.pieces(", 1, true) ~= nil, "pieces through the effects budget")
		check(string.find(gfx, "PLACEHOLDER ART", 1, true) ~= nil, "placeholder art is labelled")
		check(
			string.find(gfx, "GaleRules.driftAt(", 1, true) ~= nil,
			"the funnel stands where the server's is"
		)
		local GF = F.gale
		for _, k in { "eyes", "eyeStreaks", "funnelRings", "debris", "inrush" } do
			local t = GF[k]
			check(t.low <= t.medium and t.medium <= t.high and t.high <= 10, k .. " stays few per preset")
			check(t.low <= 4, k .. " is cheap on phones")
		end
		check(GF.eyes.high * GF.eyeStreaks.high <= 48, "every cyclone at once stays a few dozen parts")
		check(has("src/client/Controllers/CombatClient.luau", "GaleFx.result("), "hooked, with a hit-stop")
		check(has("src/client/init.client.luau", "GaleFx.init()"), "started on the device")
		check(has("src/client/Fx/AimPreview.luau", "eff.drift"), "the aim shows where the funnel travels")
		-- cast animations
		local seen = {}
		for _, id in GALE do
			local row = A.list[id]
			local clip = HeroAnim.castClip(row, nil, 1)
			check(HeroAnim.CLIPS[clip] ~= nil, id .. " plays " .. clip)
			if row.slot ~= "basic" then
				check(HeroAnim.ABILITY_CLIPS[id] ~= nil, id .. " has its own cast clip")
				check(not seen[clip], id .. " does not share " .. clip)
				seen[clip] = true
			end
		end
		check(HeroAnim.BASIC_CLIPS.Gale and #HeroAnim.BASIC_CLIPS.Gale == 2, "a left and right flick")
		check(HeroAnim.PATH_CLIPS.Gale ~= nil, "a fallback for new rows")
		-- icons: all eight on a sheet of their own, 22 (not uploaded yet: id 0 until nate's OK)
		local sheet = Config.Icons.ability.GustDart and Config.Icons.ability.GustDart[1]
		check(sheet == 22, "the Gale icons are on sheet 22")
		for _, id in GALE do
			local ic = Config.Icons.ability[id]
			check(ic ~= nil and ic[1] == sheet, id .. " is on the Gale sheet")
		end
		for id, ic in Config.Icons.ability do
			if ic[1] == sheet then
				-- (the held beam and breath, 2026-11-23, sit after the eight in cells 8 and 9 of that unuploaded sheet)
				local held = (id == "SearingGaze" or id == "RimeBreath") and ic[2] >= 8
				check(
					A.list[id] and (A.list[id].set == "Gale" or held),
					id .. " shares the sheet only with Gale"
				)
			end
		end
		check(
			sheet ~= nil and Config.Icons.sheets[sheet].file == "icons_" .. sheet .. ".png",
			"the sheet's file"
		)
		check(fs.isFile("art/export/icons/icons_22.png"), "the sheet is drawn")
	end)

	test("Gale path: every move has its own sound, capped (PLACEHOLDER SOUND)", function()
		local AU = Config.Audio
		for _, m in { "cast", "super", "hit", "charge" } do
			check(SoundPick.resolve(Config, AU.paths.Gale[m]) ~= nil, "Gale " .. m .. " sound plays")
		end
		local keys = {}
		for _, rows in AU.moves do
			for _, s in rows do
				local key = tostring(s.clip) .. "@" .. tostring(s.clipPitch)
				keys[key] = (keys[key] or 0) + 1
			end
		end
		for _, id in GALE do
			local rows = AU.moves[id]
			check(rows ~= nil, id .. " has its own sound rows")
			local row = A.list[id]
			local main = if row.slot == "super" then "super" else "cast"
			check(rows and rows[main] ~= nil, id .. " has its own " .. main)
			for moment, s in rows or {} do
				check(SoundPick.resolve(Config, s) ~= nil, id .. " " .. moment .. " plays")
				check(s.volume <= AU.moveCap, id .. " " .. moment .. " stays under the cap")
				local key = tostring(s.clip) .. "@" .. tostring(s.clipPitch)
				check(keys[key] == 1, id .. " " .. moment .. " is its own sound (" .. key .. ")")
			end
		end
		check(
			AU.moves.HowlingFunnel.done and AU.moves.HowlingFunnel.done.boom,
			"the collapse ducks the music"
		)
		check(
			has("src/client/Fx/GaleFx.luau", 'Juice.move(row.id, "done"'),
			"the collapse and the rush back play"
		)
	end)

	test("Gale path: phones fit ten Elemental tabs, never under the tap minimum", function()
		local n = #AbilityRules.paths(Config, "Elemental")
		check(n == 10, "ten Elemental paths")
		local ls = src("src/client/Ui/LoadoutScreen.luau")
		check(
			string.find(ls, "local twoRows = compact and n > 5", 1, true) ~= nil,
			"more than five take two rows"
		)
		-- the smallest phone (iPhone SE, 667 wide): ten tabs in two rows of five stay over the tap minimum
		local tabsW = 667 * 0.94 - 20
		check((tabsW / math.ceil(n / 2)) - 6 >= Config.Ui.phone.minTap, "each tab stays tap-sized")
		check(#string.upper(A.setName.Gale) + #" PASS" <= 12, "the tab's name fits, with PASS")
	end)
end
