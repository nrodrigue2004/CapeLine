-- The Mimic path (Shapeshifter, 2026-11-21; nate picked Mix for the paths plan: Size, Morph, Mimic; the copycat).
-- Checked here:
--   * 8 original abilities numbered 201 to 208 on the Shapeshifter (its third path, the 26th set, after the
--     Elemental's Magnetism): a basic, a travel move, 5 skills with 2 mods and a capstone, a super; every damaging
--     move breaks buildings and ground; Grand Mimicry out-damages any skill by far and wrecks the block; Blade Arms is
--     its one charge-up (Ricochet gave its up; Trick Shot, a spec example, keeps its), so the count stays in range
--   * Shared.MimicRules: the skin a slap takes and its buff, the basic in a skin, the echo families (never a copy of a
--     player's move, weapon or Robux item), the hammers, the ambush, the strongest robot, the draw set
--   * the server wiring (CombatService: skins, guise, echo, hammers, the giant; StealthService: the guise as a cloak
--     robots lose; HeroService: the echo hook; ThrowService: the car check), fair in PvP (pvpCC caps)
--   * every move's own look, cast clip, icon (sheet 20) and sound row; phones: caps per preset, three Shapeshifter tabs
--   * Mirror Double as a true copy of its hero (nate 2026-11-22; Shared.MirrorCopy, Config.Mimic.copy): the hero's own
--     moves at a share, the swirl, the wire row, PvP (hit by enemies only, revealed after a moment, glass), phones
-- Called from tests/run.luau: require("./mimic_test")({ test = test, check = check, Config = Config })
-- ONLY="Mimic path" runs just these.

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
	local MimicRules = require("../src/shared/MimicRules")
	local A = Config.Abilities
	local DS = Config.Destruction
	local M = Config.Mimic

	local function src(path: string): string
		return fs.readFile(path)
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end

	local MIMIC = {
		"QuicksilverJab",
		"LiquidSlide",
		"RobotGuise",
		"MaterialSkin",
		"BladeArms",
		"MirrorDouble",
		"EchoShot",
		"GrandMimicry",
	}

	test("Mimic path: the Shapeshifter's 3rd, 8 original moves, numbers 201 to 208", function()
		local at = table.find(A.sets, "Mimic")
		check(at == 26 and A.setName.Mimic == "Mimic", "the 26th path (Energy the 27th came after it)")
		check(table.find(Config.Classes.Shapeshifter.paths, "Mimic") == 3, "the Shapeshifter's third")
		check(AbilityRules.archetypeOf(Config, "Mimic") == "Shapeshifter", "Mimic is the Shapeshifter's")
		check(AbilityRules.pathReady(Config, "Mimic"), "playable")
		check(ProfileSchema.PATHS[at :: number] == "Mimic", "saved by name, appended (no migration)")
		check(ProfileSchema.PATH_ARCH.Mimic == "Shapeshifter", "its archetype in the save")
		check(
			CreatorRules.pickOk(Config, "Shapeshifter", "Mimic", "hero", "flight"),
			"a Mimic hero can be made"
		)
		check(CreatorRules.pickOk(Config, "Shapeshifter", "Mimic", "villain", "speed"), "and a villain")
		check(Remotes.HeroLoadout.schema[2].max == #A.sets, "Hero.Loadout takes every path")
		check(
			Remotes.HeroCreate.schema[4].max >= #Config.Classes.Shapeshifter.paths,
			"Hero.Create takes the 3rd"
		)
		check(A.starter.Mimic ~= nil and #A.starter.Mimic == 2, "starter skills")
		check(Config.Enemies.EvilTwin.twin.paths.Mimic ~= nil, "the evil twin fights as Mimic")
		local c = A.setColor.Mimic
		check(c ~= nil and #c == 3, "its colour")
		local slots = { basic = 0, skill = 0, super = 0 }
		for i, id in MIMIC do
			local row = A.list[id]
			check(row ~= nil and row.set == "Mimic" and row.num == 200 + i, id .. " is number " .. 200 + i)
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
				-- original names only: nothing from real shows, films or comics about copycats and liquid metal
				local name = string.lower(row.name)
				for _, bad in
					{ "t-1000", "mystique", "venom", "symbiote", "amazo", "copycat", "mirror master" }
				do
					check(string.find(name, bad, 1, true) == nil, id .. " is original")
				end
			end
		end
		check(slots.basic == 1 and slots.skill == 6 and slots.super == 1, "a basic, 6 skills, a super")
		check(
			A.list.LiquidSlide.travel and A.list.LiquidSlide.shape == "dash",
			"Liquid Slide is the travel power"
		)
		local seen = {}
		for _, id in A.order do
			local n = A.list[id].num
			check(not seen[n], "number " .. n .. " once")
			seen[n] = true
		end
	end)

	test("Mimic path: one charge-up (Blade Arms), Ricochet gave its up, the count stays in range", function()
		local n, mine = 0, 0
		for _, row in A.list do
			if row.charge then
				n += 1
				if row.set == "Mimic" then
					mine += 1
				end
			end
		end
		check(n >= 22 and n <= #A.sets + 5, string.format("about 24, at most paths + 5 (%d)", n))
		check(mine == 1 and A.list.BladeArms.charge ~= nil, "Mimic's one charge-up power")
		check(
			A.list.Ricochet.charge == nil and A.list.TrickShot.charge ~= nil,
			"the Gunslinger keeps Trick Shot's (a spec example)"
		)
		check(ChargeRules.power(A.list.BladeArms), "it charges as a power")
		check(
			MimicRules.armsPick(0) == "blades" and MimicRules.armsPick(0.5) == "blades",
			"blades until full"
		)
		check(MimicRules.armsPick(1) == "hammers", "a full charge swings hammers")
		local eff = AbilityRules.effective(Config, "BladeArms", 1)
		local struct0, cone0 = eff.structDmg, eff.cone
		MimicRules.hammers(M, eff)
		check(eff.status == "stun" and eff.statusDur == M.arms.hammerStun and eff.hammer, "the hammers stun")
		check(eff.structDmg > struct0 and eff.cone < cone0, "a narrower smash that breaks more")
	end)

	test("Mimic path: Grand Mimicry does crazy damage and wrecks the block", function()
		local sup = A.list.GrandMimicry
		check(
			sup.slot == "super" and sup.shape == "field" and sup.mimicGiant,
			"a field super: the giant copy"
		)
		local total = sup.coeff * (sup.duration / sup.tick) + (sup.endCoeff or 0)
		local best = 0
		for _, id in MIMIC do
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
			"every smash breaks, then the melt wrecks the block"
		)
		check(sup.pvpCC ~= nil and sup.pvpCC <= 1, "its stun on a player is short")
		local base = AbilityRules.effective(Config, "GrandMimicry", 5, 1)
		local cap = AbilityRules.effective(Config, "GrandMimicry", 5, 1, { sup.cap })
		check((cap.endCoeff or 0) > (base.endCoeff or 0), "Perfect Mimic's melt hits harder")
		check(A.list.BladeArms.structDmg >= 1000, "Blade Arms cuts through walls")
		check(A.list.MaterialSkin.structDmg >= 500, "the slap cracks what it touched")
		check(A.list.LiquidSlide.structDmg > 0, "the slide's splash cracks the street")
		check(M.giant.scale > 1 and M.giant.every > 0, "the copy is a giant, smashing on a beat")
	end)

	test("Mimic path: MimicRules (skins, echo, ambush, strongest, draw set)", function()
		-- skins: water first, then a car, then a wall, else quicksilver
		check(MimicRules.pickSkin(true, true, true) == "water", "water first")
		check(MimicRules.pickSkin(false, true, true) == "steel", "then a car is steel")
		check(MimicRules.pickSkin(false, false, true) == "brick", "then a wall is brick")
		check(MimicRules.pickSkin(false, false, false) == "quicksilver", "else its own quicksilver")
		for _, name in M.order do
			local s = M.skins[name]
			check(s ~= nil and MimicRules.skinOf(M, s.id) == name, name .. " round trips on the wire")
			check(MimicRules.skinId(M, name) == s.id, name .. "'s id")
			check(s.value > 0 and s.value <= 0.35, name .. " is a modest buff")
		end
		check(MimicRules.skinId(M, nil) == 0 and not MimicRules.isSkin(M, "gold"), "no skin")
		local eff = MimicRules.skinBuff(M, { skinMult = 0.3 }, "brick")
		check(
			eff.buff == "mitigation" and math.abs(eff.value - 0.3 * 1.3) < 1e-9,
			"Hard Copy: more of the skin"
		)
		check(eff.skinName == "brick", "the skin's name")
		-- the basic in a skin
		local jab = AbilityRules.effective(Config, "QuicksilverJab", 1)
		MimicRules.apply(M, jab, "brick", nil)
		check(
			jab.structDmg == M.skins.brick.basic.structDmg and jab.mimicSkin == "brick",
			"a brick fist breaks walls"
		)
		local wet = AbilityRules.effective(Config, "QuicksilverJab", 1)
		MimicRules.apply(M, wet, "water", nil)
		check(wet.radius >= M.skins.water.basic.radius and wet.status == "slow", "a water fist splashes")
		-- echo: families from robots and moves, fresh only within the memory
		check(MimicRules.familyOfRobot("bomber", false) == "blast", "a bomber's hit is a blast")
		check(MimicRules.familyOfRobot("striker", true) == "slam", "a melee blow is a slam")
		check(MimicRules.familyOfRobot("sniper", false) == "shot", "the rest are shots")
		check(MimicRules.familyOfRobot(nil, false, true) == "blast", "a boss is a blast")
		check(
			MimicRules.familyOfShape("bolt") == "shot" and MimicRules.familyOfShape("nova") == "blast",
			"shapes"
		)
		check(MimicRules.familyOfShape("buff") == nil, "a buff has nothing to echo")
		local rec = { fam = "slam", at = 10 }
		check(MimicRules.echoNow(rec, 15, M.echo.memory) == rec, "fresh")
		check(MimicRules.echoNow(rec, 10 + M.echo.memory + 1, M.echo.memory) == nil, "forgotten")
		for name, f in M.echo.families do
			check(MimicRules.familyOf(M, MimicRules.familyId(M, name)) == name, name .. " round trips")
			check(f.coeff >= 1 and f.coeff <= 1.3, name .. " is a fixed, modest change")
		end
		local row = AbilityRules.effective(Config, "EchoShot", 1)
		local plain = row.coeff
		MimicRules.apply(M, row, nil, nil)
		check(row.echoFam == "self" and row.coeff == plain, "nothing to copy: the row as it is")
		local slam = AbilityRules.effective(Config, "EchoShot", 1)
		MimicRules.apply(M, slam, nil, { fam = "slam", at = 0 })
		check(
			math.abs(slam.coeff - plain * M.echo.families.slam.coeff) < 1e-9 and slam.status == "knockup",
			"a slam comes back as a slam"
		)
		local ally = AbilityRules.effective(Config, "EchoShot", 1)
		MimicRules.apply(M, ally, nil, { fam = "blast", set = "Fire", ally = true, at = 0 })
		check(ally.echoSet == "Fire" and ally.coeff > plain, "an ally's skill: their colour, a little more")
		check(ally.weapon == nil and ally.robux == nil, "nothing a player owns is copied")
		local back = AbilityRules.effective(Config, "EchoShot", 1, 1, { A.list.EchoShot.cap })
		MimicRules.apply(M, back, nil, { fam = "shot", at = 0 })
		check(back.coeff > plain * M.echo.families.shot.coeff, "Return to Sender: a robot's own hit, harder")
		-- the ambush: the first attack out of a guise
		local guise = AbilityRules.effective(Config, "RobotGuise", 1, 1, { A.list.RobotGuise.cap })
		local hit = { coeff = 1, endCoeff = 2 }
		MimicRules.ambush(hit, guise)
		check(hit.coeff > 1 and hit.endCoeff > 2 and hit.ambushed, "the ambush hits harder")
		check(hit.status2 == "stun", "Inside Job stuns")
		-- the strongest robot: a boss first, then the most health, the lowest id on a tie
		local foes = {
			{ id = 3, kind = "SparkDrone", maxHp = 100 },
			{ id = 2, kind = "Brute", maxHp = 400 },
			{ id = 1, kind = "Brute", maxHp = 400 },
		}
		check(MimicRules.strongest(foes).id == 1, "most health, lowest id")
		table.insert(foes, { id = 9, kind = "boss", maxHp = 0, boss = true })
		check(MimicRules.strongest(foes).boss, "a boss first")
		check(MimicRules.strongest({}) == nil, "nothing in range")
		-- the draw set: your own always, then the nearest up to the preset's cap
		local list = { { "me", 900, true } }
		for i = 1, 20 do
			table.insert(list, { "p" .. i, i * 10, false })
		end
		local low = MimicRules.drawSet(M, "low", list)
		local n = 0
		for _ in low do
			n += 1
		end
		check(low.me and low.p1 and not low.p20 and n == M.draw.low + 1, "own plus the nearest few")
		check(M.draw.low <= M.draw.medium and M.draw.medium <= M.draw.high and M.draw.high <= 16, "caps")
		check(MimicRules.copyLabel("giant", nil) == "giant:none", "analytics label")
	end)

	test("Mimic path: the server wiring (skins, guise, echo, hammers, giant, PvP, analytics)", function()
		local cs = src("src/server/Services/CombatService.luau")
		for _, needle in
			{
				"MimicRules.apply(",
				"MimicRules.echoNow(hero.echo",
				"MimicRules.skinBuff(M, eff, MimicRules.pickSkin(wet, car, wall))",
				"MimicRules.armsPick(eff.chargeLevel)",
				"MimicRules.hammers(Config.Mimic, eff)",
				'CombatService.guiseBreak(hero, "attack")',
				"MimicRules.ambush(eff, guise)",
				"MimicRules.strongest(foes)",
				"CombatService.guiseStart(hero, eff, kind, eff.duration)",
				"HeroService.echoHook = function(hero: any, source: any)",
				'hero.player:SetAttribute("Skin", eff.skinName)',
				'"mimic_copy"',
			}
		do
			check(string.find(cs, needle, 1, true) ~= nil, "CombatService: " .. needle)
		end
		check(
			has("src/server/Services/HeroService.luau", "HeroService.echoHook(hero, source)")
				or has("src/server/Services/HeroService.luau", "HeroService.echoHook("),
			"every hit taken is remembered"
		)
		local ss = src("src/server/Services/StealthService.luau")
		check(
			string.find(ss, "CombatService.guiseStart = ", 1, true) ~= nil,
			"StealthService starts the guise"
		)
		check(string.find(ss, "CombatService.guiseBreak = ", 1, true) ~= nil, "and breaks it")
		check(string.find(ss, '"Guise"', 1, true) ~= nil, "devices see the guise")
		check(has("src/server/Services/ThrowService.luau", "CombatService.carNearHook = "), "a car to touch")
		check(Config.Minions.kinds.mirror and Config.Minions.kinds.mirror.set == "Mimic", "the mirror double")
		check(A.list.MirrorDouble.minions == "mirror", "summoned through the minion system")
		check(
			AnalyticsSchema.EVENTS.mimic_copy ~= nil and Config.Analytics.lowPriority.mimic_copy,
			"analytics"
		)
		-- PvP: every stun or knock on a player is capped, and the guise hides a hero from robots, never from players
		for _, id in MIMIC do
			local row = A.list[id]
			if
				row.slot ~= "basic"
				and (row.status or row.knockup or row.endStatus)
				and (row.coeff or 0) > 0
			then
				check(row.pvpCC == nil or row.pvpCC <= 1, id .. "'s hold on a player is short")
			end
		end
		check(
			not string.find(ss, 'setAttr(hero, "Cloaked", true)\n\t\t-- guise', 1, true),
			"players still see a hero in a guise"
		)
	end)

	test("Mimic path: every move looks, moves, sounds and shows as its own", function()
		local FM = Config.FxMoves
		local F = Config.Fx
		local cfx = src("src/client/Fx/CombatFx.luau")
		local afx = src("src/client/Fx/AbilityFx.luau")
		local flairs, hits = {}, {}
		for _, id in MIMIC do
			local r = FM.moves[id]
			check(r ~= nil, id .. " has an effect recipe")
			if r then
				check(not flairs[r.flair] and not hits[r.hit], id .. " flair and hit are its own")
				flairs[r.flair], hits[r.hit] = true, true
			end
		end
		local p = F.paths.Mimic
		check(
			p and p.piece == "droplet" and p.mark == "mercurysplash" and p.super.look == "grandmimic",
			"the path look"
		)
		for _, other in { "Colossus", "Morph", "Magnet", "Reality", "Tide", "Gadgeteer" } do
			check(
				p.cast ~= F.paths[other].cast
					and p.mark ~= F.paths[other].mark
					and p.head ~= F.paths[other].head
					and p.piece ~= F.paths[other].piece,
				"not " .. other .. "'s look"
			)
		end
		check(F.lib.setElement.Mimic == "mimicry" and F.lib.elements.mimicry ~= nil, "its own particles")
		for _, kind in { "quickdrop", "mirrorglint", "scanpixel" } do
			check(F.lib.kinds[kind] ~= nil, kind .. " particles")
		end
		check(F.words.Mimic and #F.words.Mimic == 3, "Comic words")
		for _, name in { "scanline", "guisescan", "palmslap", "armblades", "mirrorrise", "mirrorpalm" } do
			check(table.find(FxPlan.CASTS, name) ~= nil, name .. " is a cast")
			check(
				string.find(cfx, "CAST." .. name .. " = function", 1, true) ~= nil,
				"CombatFx draws CAST." .. name
			)
		end
		for _, name in
			{ "SUPER.grandmimic", "MARK.mercurysplash", "HEAD.stretchfist", "PIECE.droplet", "DASH.pour" }
		do
			check(string.find(cfx, name .. " = function", 1, true) ~= nil, "CombatFx draws " .. name)
		end
		for _, name in
			{
				"TRAIL.stretch",
				"TRAIL.slick",
				"TRAIL.echotrail",
				"HIT.dropsplash",
				"HIT.puddleup",
				"HIT.visorblink",
				"HIT.slapprint",
				"HIT.slicegleam",
				"HIT.glassburst",
				"HIT.rebound",
				"HIT.chromewave",
				"FLAIR.chromeflex",
				"FLAIR.melt",
				"FLAIR.copyscan",
				"FLAIR.skinwave",
				"FLAIR.bladeform",
				"FLAIR.mirrorpane",
				"FLAIR.echoripple",
				"FLAIR.liquidrise",
				"SCREEN.scanscreen",
			}
		do
			check(string.find(afx, name .. " = function", 1, true) ~= nil, "AbilityFx draws " .. name)
		end
		-- the path's own moments: capped per preset, through FxLib's budgets, shakes through the camera
		local mfx = src("src/client/Fx/MimicFx.luau")
		check(string.find(mfx, "CameraController.shake(", 1, true) ~= nil, "shakes through the camera")
		check(
			string.find(mfx, "MF.giantParts[QualityController.name]", 1, true) ~= nil,
			"the giant capped per preset"
		)
		check(
			string.find(mfx, "MimicRules.drawSet(M, QualityController.name", 1, true) ~= nil,
			"skins drawn by preset"
		)
		check(string.find(mfx, "FxLib.pieces(", 1, true) ~= nil, "pieces through the effects budget")
		check(string.find(mfx, "PLACEHOLDER ART", 1, true) ~= nil, "placeholder art is labelled")
		check(string.find(mfx, "restore(p)", 1, true) ~= nil, "a recolour is put back")
		check(
			string.find(cfx, "MIMI.cfg.giantParts[QualityController.name]", 1, true) ~= nil,
			"the super's columns capped per preset"
		)
		local G = F.mimic.giantParts
		check(G.low <= G.medium and G.medium <= G.high and G.high <= 12, "the giant stays a handful of parts")
		local cc = src("src/client/Controllers/CombatClient.luau")
		check(string.find(cc, "MimicFx.result(", 1, true) ~= nil, "hooked, with a hit-stop")
		check(has("src/client/init.client.luau", "MimicFx.init()"), "skins and guises drawn")
		check(has("src/client/Fx/MinionFx.luau", "mirror = {"), "the mirror double has a body")
		-- cast animations
		local seen = {}
		for _, id in MIMIC do
			local row = A.list[id]
			local clip = HeroAnim.castClip(row, nil, 1)
			check(HeroAnim.CLIPS[clip] ~= nil, id .. " plays " .. clip)
			if row.slot ~= "basic" then
				check(HeroAnim.ABILITY_CLIPS[id] ~= nil, id .. " has its own cast clip")
				check(not seen[clip], id .. " does not share " .. clip)
				seen[clip] = true
			end
		end
		check(HeroAnim.BASIC_CLIPS.Mimic and #HeroAnim.BASIC_CLIPS.Mimic == 2, "a left and right stretch jab")
		check(HeroAnim.PATH_CLIPS.Mimic ~= nil, "a fallback for new rows")
		-- icons: sheet 20, after Magnetism's 19 (not uploaded yet: id 0 until nate's OK)
		for _, id in MIMIC do
			local ic = Config.Icons.ability[id]
			check(ic ~= nil and ic[1] == 20, id .. " is on sheet 20")
		end
		check(Config.Icons.sheets[20].file == "icons_20.png", "sheet 20")
	end)

	test("Mimic path: every move has its own sound, capped (PLACEHOLDER SOUND)", function()
		local AU = Config.Audio
		for _, m in { "cast", "super", "hit", "charge" } do
			check(SoundPick.resolve(Config, AU.paths.Mimic[m]) ~= nil, "Mimic " .. m .. " sound plays")
		end
		local keys = {}
		for _, rows in AU.moves do
			for _, s in rows do
				local key = tostring(s.clip) .. "@" .. tostring(s.clipPitch)
				keys[key] = (keys[key] or 0) + 1
			end
		end
		for _, id in MIMIC do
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
		check(AU.moves.GrandMimicry.done and AU.moves.GrandMimicry.done.boom, "the melt ducks the music")
		check(has("src/client/Fx/MimicFx.luau", 'Juice.move(row.id, "done"'), "the melt and the shed play")
	end)

	test("Mimic path: phones fit three Shapeshifter tabs", function()
		check(#AbilityRules.paths(Config, "Shapeshifter") == 3, "three Shapeshifter paths")
		local tabsW = 667 * 0.94 - 20
		check((tabsW / 3) - 6 >= Config.Ui.phone.minTap, "each tab stays tap-sized on one row")
		check(#string.upper(A.setName.Mimic) <= 12, "the tab's name fits")
	end)

	test("Mimic path: Mirror Double is a copy of its hero", function()
		local MirrorCopy = require("../src/shared/MirrorCopy")
		local MinionRules = require("../src/shared/MinionRules")
		local MC = M.copy
		local MK = Config.Minions.kinds.mirror
		local row = A.list.MirrorDouble
		check(MK.copy == true and MK.set == "Mimic", "the mirror minion is a copy of its hero")
		check(MK.health <= 0.2, "low health: glass")
		check(
			row.cap.name == "Mirror Swirl" and row.cap.set.minionCount == 3,
			"the capstone swirls three copies"
		)
		check(row.cap.set.copySwirl == true, "and they swirl first")
		-- the hero's own moves, the basic between each skill; never a travel move, a summon, a buff or a super
		local lo = {
			basic = "QuicksilverJab",
			skills = { "LiquidSlide", "MirrorDouble", "RobotGuise", "BladeArms", "EchoShot" },
		}
		local moves = MirrorCopy.moves(lo, A.list, MC)
		check(#moves == 4, "the basic and two attacking skills in turn (" .. #moves .. ")")
		check(
			moves[1] == "QuicksilverJab" and moves[2] == "BladeArms",
			"basic first, then the first attacking skill"
		)
		check(moves[3] == "QuicksilverJab" and moves[4] == "EchoShot", "then the basic and the next")
		for _, id in moves do
			local r = A.list[id]
			check(not r.travel and not r.minions and not r.buff and r.slot ~= "super", id .. " is an attack")
		end
		check(
			MirrorCopy.pick(moves, 1) == "QuicksilverJab" and MirrorCopy.pick(moves, 6) == "BladeArms",
			"in turn"
		)
		local none = MirrorCopy.moves({ basic = nil, skills = { "RobotGuise" } }, A.list, MC)
		check(#none == 1 and none[1] == MC.fallback, "nothing usable: the Mimic basic")
		-- another path's loadout copies that path's moves
		local other = MirrorCopy.moves(ProfileSchema.newLoadout(), A.list, MC)
		check(#other >= 2 and other[1] == "ZapBolt", "a Volt loadout's copy throws Volt moves")
		-- weaker than the hero, area capped, Destruction kept small
		for _, id in moves do
			local r = A.list[id]
			local c = MirrorCopy.coeff(r, MC.share, MC)
			check(c < (r.coeff or 0) or c == MC.minCoeff, id .. "'s copy is weaker than the hero's")
			check(MirrorCopy.area(r, MC) <= MC.areaMax, id .. "'s area stays small")
			check(MirrorCopy.struct(r, MC.share, MC) <= MC.structMax, id .. "'s wall damage stays small")
		end
		check(MC.swirlShare <= MC.share, "three swirling copies hit softer each")
		check(MC.share * 3 < 1.2, "three copies together are no stronger than the hero")
		-- PvP: revealed after a moment, its own hero sees it at once; glass
		check(
			not MirrorCopy.revealed(0.5, MC, false) and MirrorCopy.revealed(MC.reveal, MC, false),
			"revealed in time"
		)
		check(MirrorCopy.revealed(0, MC, true), "its hero sees it at once")
		check(MC.reveal <= 2, "the fake works only for a moment")
		check(MirrorCopy.pvpTaken(100, MC) >= 100, "an enemy's blows pop it quickly")
		-- it moves and casts like a hero (HeroAnim clips)
		local W = MinionRules.STATE.walk
		local base, act = MirrorCopy.clip(W, A.list.BladeArms, 1, 0.1, 9, W)
		check(
			base == "runFast" and act ~= nil and HeroAnim.CLIPS[act] ~= nil,
			"runs and casts the move's own clip"
		)
		local b2, a2 = MirrorCopy.clip(MinionRules.STATE.idle, nil, 1, 9, 0.1, W)
		check(b2 == nil and a2 == "flinch", "it flinches when hit")
		check(HeroAnim.CLIPS.runFast ~= nil and HeroAnim.CLIPS.flinch ~= nil, "the clips exist")
		-- the swirl: round its hero, then it fights
		local book = MinionRules.newBook()
		local MCfg = Config.Minions
		local m = MinionRules.spawn(book, MCfg, {
			kind = "mirror",
			owner = 9,
			x = 0,
			y = 0,
			z = 0,
			now = 0,
			ownerMax = 1000,
			dur = 12,
			coeff = 0.3,
			num = row.num,
			copy = true,
		})
		m.orbitUntil, m.orbitIx, m.orbitN, m.orbitR, m.orbitSpin = 3, 2, 3, MC.swirl.radius, MC.swirl.spin
		local owner = { x = 10, y = 0, z = 0 }
		local robot = { id = 4, x = 14, y = 0, z = 0, r = 2 }
		check(MinionRules.step(m, MK, 0.1, 1, owner, { robot }) == nil, "swirling: no attack yet")
		local d = math.sqrt((m.x - 10) ^ 2 + m.z ^ 2)
		check(math.abs(d - MC.swirl.radius) < 0.01, "it circles its hero")
		local hit
		for t = 3.1, 6, 0.1 do
			hit = hit or MinionRules.step(m, MK, 0.1, t, owner, { robot })
		end
		check(hit == robot, "then it fights")
		m.move = A.list.BladeArms.num
		local wire = MinionRules.pack(m)
		check(
			#wire == 13 and wire[12] == A.list.BladeArms.num and wire[13] == 4,
			"its wire row names the move and target"
		)
		check(MinionRules.hurt(m, m.maxHp) and m.ended == "health", "a hit at no health pops it")
		-- phones: copies and parts capped per preset, the rig never trimmed
		check(
			MC.draw.low <= 2 and MC.parts.low <= 50 and MC.shards.low <= 8,
			"phones draw few copies, parts and shards"
		)
		local parts = {}
		for _ = 1, 16 do
			table.insert(parts, { 1, true })
		end
		for i = 1, 30 do
			table.insert(parts, { i * 0.1, false })
		end
		local drop = MirrorCopy.trim(parts, 40)
		check(#drop == 6, "trims down to the cap")
		for _, i in drop do
			check(not parts[i][2], "never a rig part")
		end
		check(drop[1] == 17, "smallest extras first")
		check(#MirrorCopy.trim(parts, 100) == 0, "under the cap nothing goes")
		-- the wiring
		local ms = src("src/server/Services/MinionService.luau")
		check(
			string.find(ms, "CombatService.copyTargets = copiesFor", 1, true) ~= nil,
			"enemy players may hit copies"
		)
		check(
			string.find(ms, "FlagService.canHit(attacker, owner)", 1, true) ~= nil,
			"only enemies who may hit its hero"
		)
		check(string.find(ms, "MirrorCopy.moves(hero.loadout", 1, true) ~= nil, "the hero's own loadout")
		local cs = src("src/server/Services/CombatService.luau")
		check(
			string.find(cs, "not c.copy and c.id < PVP_BASE", 1, true) ~= nil,
			"minions never go for copies"
		)
		check(string.find(cs, "CombatService.copyHitHook(cand.id, raw)", 1, true) ~= nil, "a hit on a copy")
		local fx = src("src/client/Fx/MirrorCopyFx.luau")
		check(
			string.find(fx, "pcall(Preview.clone, char, true)", 1, true) ~= nil,
			"the hero's own body and look"
		)
		check(string.find(fx, "MirrorCopy.revealed(", 1, true) ~= nil, "the marker after a moment")
		check(not string.find(fx, "Blood", 1, true), "glass, never blood")
		check(
			has("src/client/Fx/MinionFx.luau", "MirrorCopyFx.make(row[10], folder)"),
			"MinionFx draws the copy"
		)
	end)
end
