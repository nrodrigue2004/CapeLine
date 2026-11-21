-- The Magnetism path (Elemental, id Magnet, 2026-11-21; nate: "I feel like we are missing shapeshifting, sound,
-- energy, magnetism", the Mix pick). Checked here:
--   * 8 original abilities numbered 193 to 200 on the Elemental (its eighth path, the 25th set, after the
--     Mystic's Reality): a basic, a travel move, 5 skills with 2 mods and a capstone, a super; every damaging
--     move breaks buildings and ground; Iron Maelstrom out-damages any skill by far and wrecks the block; Repel Wave
--     is its one charge-up (the Swordsman's Rising Blade gave its up), so the count stays in the spec's range
--   * Shared.MagnetRules: metal on robots only, the strip marks and the stripped shell, the cone and the vortex picks,
--     Polarity Flip's partners (never players), the fling count and its cap
--   * the server wiring (CombatService: strip, metal, flip, pull, fling, vortex; ThrowService's hooks reuse yank, the
--     throw arc, the landing hit and ImpactService.throwWall), fair in PvP (players are not metal: pvpCC caps)
--   * every move's own look, cast clip, icon (sheet 19) and sound row; phones: caps per preset, eight Elemental tabs
-- Called from tests/run.luau: require("./magnet_test")({ test = test, check = check, Config = Config })
-- ONLY="Magnetism path" runs just these.

local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local AbilityRules = require("../src/shared/AbilityRules")
	local ProfileSchema = require("../src/shared/ProfileSchema")
	local CreatorRules = require("../src/shared/CreatorRules")
	local BuildingState = require("../src/shared/BuildingState")
	local ChargeRules = require("../src/shared/ChargeRules")
	local FxPlan = require("../src/shared/FxPlan")
	local HeroAnim = require("../src/shared/HeroAnim")
	local SoundPick = require("../src/shared/SoundPick")
	local Remotes = require("../src/shared/Remotes")
	local AnalyticsSchema = require("../src/shared/AnalyticsSchema")
	local MagnetRules = require("../src/shared/MagnetRules")
	local A = Config.Abilities
	local DS = Config.Destruction

	local function src(path: string): string
		return fs.readFile(path)
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end

	local MAGNET = {
		"LodestoneShot",
		"ScrapSurf",
		"Attract",
		"PolarityFlip",
		"ScrapOrbit",
		"PlateRipper",
		"RepelWave",
		"IronMaelstrom",
	}

	test("Magnetism path: the Elemental's 8th, 8 original moves, numbers 193 to 200", function()
		local at = table.find(A.sets, "Magnet")
		check(
			at ~= nil and at == 25 and A.setName.Magnet == "Magnetism",
			"the 25th path (Energy came after it), shown as Magnetism"
		)
		check(table.find(Config.Classes.Elemental.paths, "Magnet") == 8, "the Elemental's eighth")
		check(AbilityRules.archetypeOf(Config, "Magnet") == "Elemental", "Magnetism is the Elemental's")
		check(AbilityRules.pathReady(Config, "Magnet"), "playable")
		check(ProfileSchema.PATHS[at :: number] == "Magnet", "saved by name, appended (no migration)")
		check(ProfileSchema.PATH_ARCH.Magnet == "Elemental", "its archetype in the save")
		check(
			CreatorRules.pickOk(Config, "Elemental", "Magnet", "hero", "flight"),
			"a Magnetism hero can be made"
		)
		check(CreatorRules.pickOk(Config, "Elemental", "Magnet", "villain", "speed"), "and a villain")
		check(Remotes.HeroLoadout.schema[2].max == #A.sets, "Hero.Loadout takes every path")
		check(Remotes.HeroCreate.schema[4].max >= 8, "Hero.Create takes the 8th")
		check(A.starter.Magnet ~= nil and #A.starter.Magnet == 2, "starter skills")
		check(Config.Enemies.EvilTwin.twin.paths.Magnet ~= nil, "the evil twin fights as Magnetism")
		local c = A.setColor.Magnet
		check(c ~= nil and #c == 3, "its colour")
		local slots = { basic = 0, skill = 0, super = 0 }
		for i, id in MAGNET do
			local row = A.list[id]
			check(row ~= nil and row.set == "Magnet" and row.num == 192 + i, id .. " is number " .. 192 + i)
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
				-- original names only: nothing from real shows, films or comics about magnetism
				local name = string.lower(row.name)
				for _, bad in
					{ "magneto", "polaris", "magnus", "electro", "master of magnetism", "asteroid m" }
				do
					check(string.find(name, bad, 1, true) == nil, id .. " is original")
				end
			end
		end
		check(slots.basic == 1 and slots.skill == 6 and slots.super == 1, "a basic, 6 skills, a super")
		check(A.list.ScrapSurf.travel and A.list.ScrapSurf.shape == "ride", "Scrap Surf is the travel power")
		-- the numbers are in order, each once (Reality's 185 to 192 before them)
		local seen = {}
		for _, id in A.order do
			local n = A.list[id].num
			check(not seen[n], "number " .. n .. " once")
			seen[n] = true
		end
	end)

	test(
		"Magnetism path: one charge-up (Repel Wave), Rising Blade gave its up, the count stays in range",
		function()
			local n, mine = 0, 0
			for _, row in A.list do
				if row.charge then
					n += 1
					if row.set == "Magnet" then
						mine += 1
					end
				end
			end
			check(n >= 22 and n <= #Config.Abilities.sets + 5, string.format("about 24 (%d)", n))
			check(mine == 1 and A.list.RepelWave.charge ~= nil, "Magnetism's one charge-up power")
			check(
				A.list.RisingBlade.charge == nil and A.list.CrescentWave.charge ~= nil,
				"the Swordsman keeps Crescent Wave's"
			)
			check(ChargeRules.power(A.list.RepelWave), "it charges as a power")
			-- a full charge flings one more thing, never past the cap
			local eff = AbilityRules.effective(Config, "RepelWave", 1)
			check(MagnetRules.flingCount(eff, 5) == eff.fling, "uncharged: its own count")
			ChargeRules.apply(Config.Combat, eff, 1)
			check(MagnetRules.flingCount(eff, 5) == A.list.RepelWave.fling + 1, "full charge: one more")
			check(MagnetRules.flingCount({ fling = 9 }, 5) == 5, "never past the cap")
		end
	)

	test("Magnetism path: Iron Maelstrom does crazy damage and wrecks the block", function()
		local sup = A.list.IronMaelstrom
		check(sup.slot == "super" and sup.shape == "field", "a field super")
		local total = sup.coeff * (sup.duration / sup.tick) + (sup.endCoeff or 0)
		local best = 0
		for _, id in MAGNET do
			if A.list[id].slot == "skill" then
				local e = AbilityRules.effective(Config, id, 1)
				local ticks = if e.tick and e.duration then e.duration / e.tick else 1
				best = math.max(best, (e.coeff or 0) * ticks + (e.endCoeff or 0) + (e.clashCoeff or 0))
			end
		end
		check(total > best * 2, string.format("out-damages any skill by far (%.1f vs %.1f)", total, best))
		check(
			BuildingState.abilityStruct(DS, sup) >= DS.superStruct * (DS.superStructMult or 1),
			"a super's destruction"
		)
		check(
			sup.structAtEnd and (sup.tickStruct or 0) > 0,
			"strips the walls, then the crush wrecks the block"
		)
		check(sup.vortex and sup.vortex <= Config.Combat.magnet.vortexMax, "drags street metal in, capped")
		check(sup.status == "pull" and sup.pvpCC ~= nil, "pulls robots; a player only a short way")
		local base = AbilityRules.effective(Config, "IronMaelstrom", 5, 1)
		local cap = AbilityRules.effective(Config, "IronMaelstrom", 5, 1, { sup.cap })
		check((cap.endCoeff or 0) > (base.endCoeff or 0), "Crusher's crush hits harder")
		check(
			A.list.RepelWave.structDmg >= 1000 and A.list.RepelWave.fling >= 1,
			"Repel Wave breaks and flings"
		)
		check(A.list.PlateRipper.tickStruct > 0, "Plate Ripper tears panels off the walls")
		check(A.list.PolarityFlip.structDmg >= 500, "the flip's clash cracks the street")
	end)

	test("Magnetism path: MagnetRules (metal, strip, cone, vortex, partners)", function()
		-- metal: robots only
		check(MagnetRules.metalMult({ metal = 0.15 }, true) == 1.15, "robots take more")
		check(MagnetRules.metalMult({ metal = 0.15 }, false) == 1, "players are not metal")
		check(MagnetRules.metalMult({}, true) == 1, "no metal: plain")
		-- strip: the stronger, longer mark wins, then it ends and is swept
		local book = {}
		MagnetRules.strip(book, 4, 0.3, 10)
		MagnetRules.strip(book, 4, 0.2, 6)
		check(book[4].value == 0.3 and book[4].untilT == 10, "the stronger, longer mark stays")
		check(math.abs(MagnetRules.stripMult(book, 4, 5) - 1.3) < 1e-9, "30% more while stripped")
		check(MagnetRules.stripMult(book, 4, 10) == 1 and MagnetRules.stripMult(book, 5, 1) == 1, "then none")
		MagnetRules.sweep(book, 11)
		check(book[4] == nil, "ended marks are swept")
		-- the stripped shell: every plate off, never more health than it has
		check(MagnetRules.stripHealth(0.9, true, 0.75) == 0.25, "stripped: drawn at the last plate's health")
		check(MagnetRules.stripHealth(0.1, true, 0.75) == 0.1, "never higher than its own")
		check(MagnetRules.stripHealth(0.9, false, 0.75) == 0.9, "not stripped: its own")
		-- the cone: in front and in range, nearest first, capped
		local spots = {
			{ id = 1, x = 0, y = 0, z = -20 },
			{ id = 2, x = 0, y = 0, z = -8 },
			{ id = 3, x = 30, y = 0, z = 0 }, -- off to the side
			{ id = 4, x = 0, y = 0, z = 15 }, -- behind
			{ id = 5, x = 2, y = 0, z = -60 }, -- too far
		}
		local ids = MagnetRules.coneTargets(spots, 0, 0, 0, -1, 30, 60, 5)
		check(#ids == 2 and ids[1] == 2 and ids[2] == 1, "in the cone, nearest first")
		check(#MagnetRules.coneTargets(spots, 0, 0, 0, -1, 30, 60, 1) == 1, "capped")
		check(MagnetRules.inCone(0, 0, 0, -1, 5, -10, 30, 60), "a little off the aim is in")
		check(not MagnetRules.inCone(0, 0, 0, -1, 10, -5, 30, 60), "far off the aim is out")
		local near = MagnetRules.nearTargets(spots, 0, 0, 25, 9)
		check(#near == 3 and near[1] == 2, "the vortex takes all round, nearest first")
		local x1, z1 = MagnetRules.vortexSpot(1, 4, 5)
		local x3, _ = MagnetRules.vortexSpot(3, 4, 5)
		check(
			math.abs(x1 - 5) < 1e-6 and math.abs(z1) < 1e-6 and math.abs(x3 + 5) < 1e-6,
			"a ring round the centre"
		)
		check(select(1, MagnetRules.vortexSpot(1, 1, 5)) == 0, "one thing lands on the centre")
		-- partners: robots near the hit one, never itself, never a player
		local hit = { id = 1, x = 0, y = 0, z = 0 }
		local cands = {
			hit,
			{ id = 2, x = 5, y = 0, z = 0 },
			{ id = 3, x = 10, y = 0, z = 0 },
			{ id = 900001, x = 2, y = 0, z = 0, hero = true },
			{ id = 4, x = 50, y = 0, z = 0 },
		}
		local mates = MagnetRules.partners(cands, hit, 20, 3)
		check(
			#mates == 2 and mates[1].id == 2 and mates[2].id == 3,
			"the nearest robots, no player, not itself"
		)
		check(#MagnetRules.partners(cands, hit, 20, 1) == 1, "capped")
		check(
			MagnetRules.metalKind({ vortex = 6 }) == "vortex"
				and MagnetRules.metalKind({ fling = 3 }) == "fling",
			"kinds"
		)
		check(MagnetRules.metalKind({ pullMetal = true }) == "pull", "pull")
	end)

	test("Magnetism path: the server wiring (strip, metal, flip, street metal, PvP, analytics)", function()
		local cs = src("src/server/Services/CombatService.luau")
		for _, needle in
			{
				"MagnetRules.stripMult(stripped, cand.id",
				"MagnetRules.metalMult(eff, true)",
				"MagnetRules.strip(stripped, c.id",
				"MagnetRules.sweep(stripped",
				"MagnetRules.partners(cands(hero)",
				"CombatService.magnetPull(hero",
				"CombatService.magnetFling(hero",
				"CombatService.magnetVortex(hero",
				"C.magnet.flingMax",
				"C.magnet.vortexMax",
				'"magnet_metal"',
			}
		do
			check(string.find(cs, needle, 1, true) ~= nil, "CombatService: " .. needle)
		end
		local ts = src("src/server/Services/ThrowService.luau")
		check(string.find(ts, "CombatService.magnetPull = function", 1, true) ~= nil, "ThrowService pulls")
		check(
			string.find(ts, "ThrowService.yank(hero, 2, ids[1]", 1, true) ~= nil,
			"through the yank (then it is held)"
		)
		check(
			string.find(ts, "ImpactService.throwWall(hero, it.weight, wallAt", 1, true) ~= nil,
			"flung metal breaks walls"
		)
		check(
			string.find(ts, "land(hero, it, from, to, true)", 1, true) ~= nil,
			"the crush lands like a throw"
		)
		check(
			string.find(ts, "VehicleService.take(it.vehicle)", 1, true) ~= nil,
			"cars are taken out of the traffic"
		)
		check(
			Config.Combat.magnet.flingMax <= 6 and Config.Combat.magnet.vortexMax <= 8,
			"throws stay capped"
		)
		check(
			has("src/client/Controllers/EnemyRenderer.luau", "function EnemyRenderer.strip("),
			"devices show the endoskeleton"
		)
		check(
			has("src/client/Controllers/EnemyRenderer.luau", "MagnetRules.stripHealth("),
			"through the same sums"
		)
		check(
			AnalyticsSchema.EVENTS.magnet_metal ~= nil and Config.Analytics.lowPriority.magnet_metal,
			"analytics"
		)
		-- PvP: players are not metal; every pull, stun or push on a player is capped
		for _, id in MAGNET do
			local row = A.list[id]
			if row.slot ~= "basic" and (row.status == "pull" or row.status == "stun" or row.flip) then
				check(row.pvpCC ~= nil and row.pvpCC <= 1, id .. "'s hold on a player is short")
			end
		end
		check(
			A.list.LodestoneShot.metal and A.list.LodestoneShot.metal > 0,
			"the basic bites harder on metal"
		)
	end)

	test("Magnetism path: every move looks, moves, sounds and shows as its own", function()
		local M = Config.FxMoves
		local F = Config.Fx
		local cfx = src("src/client/Fx/CombatFx.luau")
		local afx = src("src/client/Fx/AbilityFx.luau")
		local flairs, hits = {}, {}
		for _, id in MAGNET do
			local r = M.moves[id]
			check(r ~= nil, id .. " has an effect recipe")
			if r then
				check(not flairs[r.flair] and not hits[r.hit], id .. " flair and hit are its own")
				flairs[r.flair], hits[r.hit] = true, true
			end
		end
		local p = F.paths.Magnet
		check(
			p and p.piece == "scrap" and p.mark == "filings" and p.super.look == "maelstrom",
			"the path look"
		)
		for _, other in { "Volt", "Pulse", "Sound", "Frost", "Fire", "Earth", "Tide", "Nature" } do
			check(
				p.cast ~= F.paths[other].cast
					and p.mark ~= F.paths[other].mark
					and p.head ~= F.paths[other].head
					and p.piece ~= F.paths[other].piece,
				"not " .. other .. "'s look"
			)
		end
		check(F.lib.setElement.Magnet == "magnetic" and F.lib.elements.magnetic ~= nil, "its own particles")
		check(F.lib.kinds.filing ~= nil and F.lib.kinds.polar ~= nil, "iron filings and pole glints")
		check(F.words.Magnet and #F.words.Magnet == 3, "Comic words")
		for _, name in { "poles", "attractlines", "polarity", "scrapring", "ripfield", "repelpush" } do
			check(table.find(FxPlan.CASTS, name) ~= nil, name .. " is a cast")
			check(
				string.find(cfx, "CAST." .. name .. " = function", 1, true) ~= nil,
				"CombatFx draws CAST." .. name
			)
		end
		for _, name in
			{ "SUPER.maelstrom", "MARK.filings", "HEAD.lodestone", "PIECE.scrap", "DASH.fieldline" }
		do
			check(string.find(cfx, name .. " = function", 1, true) ~= nil, "CombatFx draws " .. name)
		end
		check(string.find(cfx, 'set == "Magnet"', 1, true) ~= nil, "Scrap Surf rides its own scrap plate")
		for _, name in
			{
				"TRAIL.filingstream",
				"TRAIL.polarline",
				"HIT.filingburst",
				"HIT.scrapkick",
				"HIT.magclamp",
				"HIT.polarclash",
				"HIT.grind",
				"HIT.platepeel",
				"HIT.repelblast",
				"HIT.scrapcrush",
				"FLAIR.polarsnap",
				"FLAIR.plateyank",
				"FLAIR.bluepole",
				"FLAIR.polarswap",
				"FLAIR.scraprise",
				"FLAIR.ripclaw",
				"FLAIR.redpole",
				"SCREEN.fieldlines",
			}
		do
			check(string.find(afx, name .. " = function", 1, true) ~= nil, "AbilityFx draws " .. name)
		end
		-- the path's own moments: capped per preset, through FxLib's budgets, shakes through the camera
		local mfx = src("src/client/Fx/MagnetFx.luau")
		check(string.find(mfx, "CameraController.shake(", 1, true) ~= nil, "shakes through the camera")
		check(
			string.find(mfx, "MF.orbit[QualityController.name]", 1, true) ~= nil,
			"the orbit capped per preset"
		)
		check(string.find(mfx, "FxLib.pieces(", 1, true) ~= nil, "pieces through the effects budget")
		check(string.find(mfx, "PLACEHOLDER ART", 1, true) ~= nil, "placeholder art is labelled")
		check(
			string.find(cfx, "MAG.ball[QualityController.name]", 1, true) ~= nil,
			"the scrap ball capped per preset"
		)
		local MF = F.magnet
		check(
			MF.orbit.low <= MF.orbit.medium and MF.orbit.medium <= MF.orbit.high and MF.orbit.high <= 12,
			"orbit"
		)
		check(MF.ball.low <= MF.ball.medium and MF.ball.medium <= MF.ball.high and MF.ball.high <= 16, "ball")
		check(MF.lines <= 6 and MF.stripped <= 6 and MF.plates <= 4, "lines and plates stay few")
		local cc = src("src/client/Controllers/CombatClient.luau")
		check(string.find(cc, "MagnetFx.result(", 1, true) ~= nil, "hooked, with a hit-stop")
		-- cast animations
		local seen = {}
		for _, id in MAGNET do
			local row = A.list[id]
			local clip = HeroAnim.castClip(row, nil, 1)
			check(HeroAnim.CLIPS[clip] ~= nil, id .. " plays " .. clip)
			if row.slot ~= "basic" then
				check(HeroAnim.ABILITY_CLIPS[id] ~= nil, id .. " has its own cast clip")
				check(not seen[clip], id .. " does not share " .. clip)
				seen[clip] = true
			end
		end
		check(HeroAnim.BASIC_CLIPS.Magnet and #HeroAnim.BASIC_CLIPS.Magnet == 2, "a left and right flick")
		check(HeroAnim.PATH_CLIPS.Magnet ~= nil, "a fallback for new rows")
		-- icons: sheet 19, after Reality's 18 (not uploaded yet: id 0 until nate's OK)
		for _, id in MAGNET do
			local ic = Config.Icons.ability[id]
			check(ic ~= nil and ic[1] == 19, id .. " is on sheet 19")
		end
		check(Config.Icons.sheets[19].file == "icons_19.png", "sheet 19")
	end)

	test("Magnetism path: every move has its own sound, capped (PLACEHOLDER SOUND)", function()
		local AU = Config.Audio
		for _, m in { "cast", "super", "hit", "charge" } do
			check(SoundPick.resolve(Config, AU.paths.Magnet[m]) ~= nil, "Magnetism " .. m .. " sound plays")
		end
		local keys = {}
		for _, rows in AU.moves do
			for _, s in rows do
				local key = tostring(s.clip) .. "@" .. tostring(s.clipPitch)
				keys[key] = (keys[key] or 0) + 1
			end
		end
		for _, id in MAGNET do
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
		check(AU.moves.IronMaelstrom.done and AU.moves.IronMaelstrom.done.boom, "the crush ducks the music")
		check(has("src/client/Fx/MagnetFx.luau", 'Juice.move(row.id, "done"'), "the clang and the crush play")
	end)

	test("Magnetism path: phones fit eight Elemental tabs in two rows", function()
		check(
			#AbilityRules.paths(Config, "Elemental") >= 8,
			"eight Elemental paths or more (Energy the ninth)"
		)
		check(
			has("src/client/Ui/LoadoutScreen.luau", "local twoRows = compact and n > 5"),
			"more than five tabs take two rows on a narrow phone"
		)
		-- the smallest phone (iPhone SE, 667 wide): eight tabs in two rows of four stay well over the tap minimum
		local tabsW = 667 * 0.94 - 20
		check((tabsW / 4) - 6 >= Config.Ui.phone.minTap, "each tab stays tap-sized")
		check(#string.upper(A.setName.Magnet) <= 12, "the tab's name fits")
	end)
end
