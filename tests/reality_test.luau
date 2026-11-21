-- The Reality path (Mystic, 2026-11-21; nate: "For mystic we can go dark, time, space, reality, soul."). Checked here:
--   * 8 original abilities numbered 185 to 192 on the Mystic (its seventh path, the 24th): a basic, 6 skills with 2
--     mods and a capstone, a super; every damaging move breaks buildings and ground; the charge-up count stays in
--     range (Sketch Drop charges)
--   * Shared.RealityRules: Unreal Step's way, the toy (harmless on robots, only a slow on players), Sketch Drop's
--     conjured car, boulder or bus, the devices' toy cap, the analytics bucket
--   * the server wiring (CombatService, CastPlan, EnemySim, Status), the device (MoveController.phaseDash,
--     RealityFx), the look (every move its own), clips, icons on its own sheet, sounds, 7 Mystic tabs on a phone
-- Called from tests/run.luau: require("./reality_test")({ test = test, check = check, Config = Config })
-- ONLY="Reality path" runs just these.

local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local AbilityRules = require("../src/shared/AbilityRules")
	local ProfileSchema = require("../src/shared/ProfileSchema")
	local CreatorRules = require("../src/shared/CreatorRules")
	local BuildingState = require("../src/shared/BuildingState")
	local HeroAnim = require("../src/shared/HeroAnim")
	local SoundPick = require("../src/shared/SoundPick")
	local Remotes = require("../src/shared/Remotes")
	local AnalyticsSchema = require("../src/shared/AnalyticsSchema")
	local Status = require("../src/shared/Status")
	local CastPlan = require("../src/shared/CastPlan")
	local RealityRules = require("../src/shared/RealityRules")
	local A = Config.Abilities
	local DS = Config.Destruction

	local function src(path: string): string
		return fs.readFile(path)
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end

	local REALITY = {
		"PanelPop",
		"UnrealStep",
		"RubberReality",
		"FlipPanel",
		"SketchDrop",
		"GlitchSlice",
		"WhatIfDouble",
		"PageTear",
	}
	-- the sheet Reality's icons sit on: its own, after Morph's uploaded sheet 17 (checked by number, never "the last")
	local SHEET = 18

	test("Reality path: the Mystic's 7th, 8 original moves, numbers 185 to 192", function()
		check(A.sets[24] == "Reality" and A.setName.Reality == "Reality", "the 24th path")
		check(A.sets[23] == "Morph", "Morph keeps the 23rd")
		check(ProfileSchema.PATHS[24] == "Reality", "saved as the 24th")
		check(table.find(Config.Classes.Mystic.paths, "Reality") == 7, "the Mystic's seventh")
		check(AbilityRules.archetypeOf(Config, "Reality") == "Mystic", "Reality is the Mystic's")
		check(AbilityRules.pathReady(Config, "Reality"), "playable")
		check(ProfileSchema.PATH_ARCH.Reality == "Mystic", "its archetype in the save")
		check(
			CreatorRules.pickOk(Config, "Mystic", "Reality", "hero", "flight"),
			"a Reality hero can be made"
		)
		check(CreatorRules.pickOk(Config, "Mystic", "Reality", "villain", "leap"), "and a villain")
		check(Remotes.HeroLoadout.schema[2].max == #A.sets, "Hero.Loadout takes path 24")
		check(Remotes.HeroCreate.schema[4].max >= #Config.Classes.Mystic.paths, "Hero.Create takes the 7th")
		check(A.starter.Reality ~= nil and #A.starter.Reality == 2, "starter skills")
		for _, id in A.starter.Reality do
			check(A.list[id] and A.list[id].set == "Reality", "starter " .. id .. " is a Reality skill")
		end
		check(Config.Enemies.EvilTwin.twin.paths.Reality ~= nil, "the evil twin fights as Reality")
		for _, other in { "Mind", "Sound", "Dark", "Blade" } do
			local c, s = A.setColor.Reality, A.setColor[other]
			check(
				c and s and math.abs(c[1] - s[1]) + math.abs(c[2] - s[2]) + math.abs(c[3] - s[3]) > 60,
				"its colour is not " .. other .. "'s"
			)
		end
		local slots = { basic = 0, skill = 0, super = 0 }
		for i, id in REALITY do
			local row = A.list[id]
			check(row ~= nil and row.set == "Reality" and row.num == 184 + i, id .. " is number " .. 184 + i)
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
				local name = string.lower(row.name)
				for _, bad in { "toon", "mxyzptlk", "scarlet", "chaos magic", "jojo", "stand" } do
					check(string.find(name, bad, 1, true) == nil, id .. " is original")
				end
			end
		end
		check(slots.basic == 1 and slots.skill == 6 and slots.super == 1, "a basic, 6 skills, a super")
		check(
			A.list.UnrealStep.travel and A.list.UnrealStep.phase,
			"Unreal Step is the travel power (a phase)"
		)
		local last = 0
		for _, id in A.order do
			local n = A.list[id].num
			check(n > last, id .. " in number order")
			last = n
		end
		check(A.byNum[192] == A.list.PageTear, "number 192 is Page Tear")
	end)

	test("Reality path: the charge-up count stays in range (Sketch Drop charges)", function()
		local n, mine = 0, 0
		for _, row in A.list do
			if row.charge then
				n += 1
				if row.set == "Reality" then
					mine += 1
				end
			end
		end
		check(n >= 22 and n <= #Config.Abilities.sets + 5, string.format("in range (%d)", n))
		check(mine == 1 and A.list.SketchDrop.charge ~= nil, "Reality's one charge-up power")
		check(A.list.GroundSlam.charge ~= nil, "the Brawler keeps Ground Slam's")
		check(A.list.DragonRise.charge == nil, "Dragon Rise gave its charge up")
		check(A.list.KiBlast.charge ~= nil, "the Martial Artist keeps Ki Blast's")
	end)

	test("Reality path: RealityRules (the phase way, toys, the conjured thing, the toy cap)", function()
		local x, y, z = RealityRules.phaseDir(0, -10, 0)
		check(x == 0 and y == 0 and z == -1, "straight down goes straight ahead")
		x, y, z = RealityRules.phaseDir(3, -4, 0)
		check(y == 0 and math.abs(x - 1) < 1e-9, "a downward aim is flattened")
		x, y, z = RealityRules.phaseDir(0, 3, 4)
		check(math.abs(y - 0.6) < 1e-9 and math.abs(z - 0.8) < 1e-9, "upward is kept, unit length")
		check(RealityRules.pvpKind({}, "toy") == "slow", "a toy is only a slow on a player")
		check(RealityRules.pvpKind({ pvpKind = "slow" }, "float") == "slow", "a row's own pvpKind")
		check(RealityRules.pvpKind({}, "stun") == "stun", "anything else as it is")
		check(RealityRules.conjurePick(1, 1) == "bus", "a full charge draws a bus")
		check(RealityRules.conjurePick(3, 0) == "boulder", "every third a boulder")
		check(RealityRules.conjurePick(4, 0.5) == "car", "else a car")
		check(RealityRules.toyLook(A.list.RubberReality) == "duck", "Rubber Reality draws ducks")
		check(RealityRules.toyLook(A.list.PageTear) == "doodle", "Page Tear draws doodles")
		local book = {}
		check(RealityRules.keepToy(book, 1, 5, "duck", 2), "first toy drawn")
		check(RealityRules.keepToy(book, 2, 3, "duck", 2), "second toy drawn")
		check(not RealityRules.keepToy(book, 3, 5, "duck", 2), "over the cap stays a robot")
		check(
			RealityRules.keepToy(book, 2, 8, "duck", 2) and book[2].untilT == 8,
			"a toy hit again lasts longer"
		)
		check(RealityRules.keepToy(book, 1, 2, "duck", 2) and book[1].untilT == 5, "never shorter")
		local gone = RealityRules.sweep(book, 6)
		check(
			#gone == 1 and gone[1] == 1 and book[1] == nil and book[2] ~= nil,
			"the sweep frees the done ones"
		)
		check(
			RealityRules.turnedBucket(0) == "none"
				and RealityRules.turnedBucket(2) == "few"
				and RealityRules.turnedBucket(9) == "many",
			"analytics buckets"
		)
		local T = Config.Fx.reality.toys
		check(T.low < T.medium and T.medium < T.high and T.low <= 8, "fewer toys on weaker presets")
		local Fo = Config.Fx.reality.folds
		check(Fo.low <= Fo.medium and Fo.medium <= Fo.high, "the page's folds per preset")
	end)

	test("Reality path: a toy is harmless (Status, EnemySim) and CastPlan's phase dash", function()
		check(Status.CC.toy == true, "toy is crowd control")
		local st = Status.new()
		Status.apply(st, "toy", 3, 0)
		check(not Status.canAct(st, 1), "a toy cannot attack")
		check(not Status.canMove(st, 1), "or walk")
		check(Status.canAct(st, 4), "and is itself again after")
		check(has("src/shared/EnemySim.luau", 'Status.has(st, "toy", now)'), "EnemySim keeps toys still")
		-- Unreal Step: the full range through anything, never down
		local eff = AbilityRules.effective(Config, "UnrealStep", 1)
		check(eff.phase and eff.range >= 30, "a long phase")
		check(has("src/shared/CastPlan.luau", "eff.through or eff.phase"), "the plan goes the whole way")
		check(has("src/shared/CastPlan.luau", "RealityRules.phaseDir("), "and never down")
		check(CastPlan ~= nil, "CastPlan loads in Lune")
	end)

	test("Reality path: the super is crazy damage and destruction; fair in PvP", function()
		local sup = AbilityRules.effective(Config, "PageTear", 1)
		local total = sup.coeff * (sup.duration / sup.tick) + (sup.endCoeff or 0)
		local best = 0
		for _, id in REALITY do
			if A.list[id].slot == "skill" then
				local e = AbilityRules.effective(Config, id, 1)
				best = math.max(best, (e.coeff or 0) + (e.endCoeff or 0) + (e.dropCoeff or 0))
			end
		end
		check(total > best * 3, string.format("out-damages any skill by far (%.1f vs %.1f)", total, best))
		check(
			BuildingState.abilityStruct(DS, A.list.PageTear) >= DS.superStruct * (DS.superStructMult or 1),
			"a super's destruction"
		)
		check(A.list.PageTear.structAtEnd and A.list.PageTear.radius >= 30, "folds the whole block")
		for _, id in { "UnrealStep", "RubberReality", "FlipPanel", "GlitchSlice", "PageTear" } do
			check(A.list[id].pvpCC ~= nil and A.list[id].pvpCC <= 1, id .. " holds a player at most a second")
		end
		for _, id in { "RubberReality", "PageTear" } do
			check(A.list[id].pvpSlow ~= nil, id .. " is only a slow on players")
		end
		check(A.list.FlipPanel.pvpKind == "slow", "Flip Panel never floats a player")
		check(
			has("src/server/Services/CombatService.luau", "RealityRules.pvpKind(eff, kind)"),
			"PvP swaps the toy"
		)
	end)

	test("Reality path: the server and device wiring", function()
		local cs = "src/server/Services/CombatService.luau"
		check(has(cs, "RealityRules.conjurePick("), "the server picks the conjured thing")
		check(has(cs, "r.cj ="), "and tells the devices")
		check(has(cs, "reality_toy"), "toys are counted")
		check(AnalyticsSchema.EVENTS.reality_toy ~= nil, "analytics event")
		check(Config.Analytics.lowPriority.reality_toy, "sampled")
		check(
			has("src/client/Controllers/MoveController.luau", "function MoveController.phaseDash("),
			"the phase"
		)
		check(
			has("src/client/Controllers/CombatClient.luau", "MoveController.phaseDash("),
			"the device phases"
		)
		check(has("src/client/Controllers/CombatClient.luau", "RealityFx.result("), "hooked for hit-stop")
		check(
			has("src/client/Controllers/CombatClient.luau", "cj = r.cj"),
			"the conjured thing reaches CombatFx"
		)
		local rfx = src("src/client/Fx/RealityFx.luau")
		check(string.find(rfx, "PLACEHOLDER ART", 1, true) ~= nil, "placeholder art is labelled")
		check(string.find(rfx, "RealityRules.keepToy(", 1, true) ~= nil, "toys capped per preset")
		check(string.find(rfx, 'FrameProf.wrap("RealityFx"', 1, true) ~= nil, "frame time is measured")
		check(string.find(rfx, "LocalTransparencyModifier", 1, true) ~= nil, "the robot hides under its toy")
	end)

	test("Reality path: every move looks, moves, sounds and shows as its own", function()
		local FM = Config.FxMoves
		local F = Config.Fx
		local cfx = src("src/client/Fx/CombatFx.luau")
		local afx = src("src/client/Fx/AbilityFx.luau")
		local flairs, hits = {}, {}
		for _, id in REALITY do
			local r = FM.moves[id]
			check(r ~= nil, id .. " has an effect recipe")
			if r then
				check(not flairs[r.flair] and not hits[r.hit], id .. " flair and hit are its own")
				flairs[r.flair], hits[r.hit] = true, true
			end
		end
		local p = F.paths.Reality
		check(p and p.super.look == "pagetear", "the path look")
		for _, other in { "Mind", "Dark", "Time", "Pulse", "Spirit", "Light" } do
			check(
				p.cast ~= F.paths[other].cast
					and p.mark ~= F.paths[other].mark
					and p.head ~= F.paths[other].head,
				"not " .. other .. "'s look"
			)
		end
		check(F.lib.setElement.Reality == "comic" and F.lib.elements.comic ~= nil, "its own particles")
		check(F.words.Reality and #F.words.Reality == 3, "Comic words")
		for _, name in
			{
				"CAST.pagepanel",
				"CAST.duckbox",
				"CAST.gravbox",
				"CAST.sketchcar",
				"CAST.glitchcut",
				"CAST.cutout",
				"SUPER.pagetear",
				"MARK.halftone",
				"HEAD.panelshot",
				"PIECE.comicpanel",
				"DASH.sketch",
			}
		do
			check(string.find(cfx, name .. " = function", 1, true) ~= nil, "CombatFx draws " .. name)
		end
		check(string.find(cfx, "function CombatFx.conjured(", 1, true) ~= nil, "the sketched car is drawn")
		for _, name in
			{
				"TRAIL.dotline",
				"TRAIL.pencil",
				"TRAIL.glitchtrail",
				"HIT.kapow",
				"HIT.erase",
				"HIT.squeak",
				"HIT.upsidedown",
				"HIT.crumple",
				"HIT.pixels",
				"HIT.cardboard",
				"HIT.papertear",
				"FLAIR.inkflick",
				"FLAIR.outline",
				"FLAIR.toypop",
				"FLAIR.flip",
				"FLAIR.sketchpad",
				"FLAIR.glitch",
				"FLAIR.paperfold",
				"FLAIR.pagecurl",
				"SCREEN.comicpage",
			}
		do
			check(string.find(afx, name .. " = function", 1, true) ~= nil, "AbilityFx draws " .. name)
		end
		-- the page screen: one ColorCorrection, no flash (Reduce flashing keeps it)
		check(string.find(afx, '"RealityScreen"', 1, true) ~= nil, "one ColorCorrection for the page")
		-- cast animations
		local seen = {}
		for _, id in REALITY do
			local row = A.list[id]
			local clip = HeroAnim.castClip(row, nil, 1)
			check(HeroAnim.CLIPS[clip] ~= nil, id .. " plays " .. clip)
			if row.slot ~= "basic" then
				check(HeroAnim.ABILITY_CLIPS[id] ~= nil, id .. " has its own cast clip")
				check(not seen[clip], id .. " does not share " .. clip)
				seen[clip] = true
			end
		end
		check(HeroAnim.BASIC_CLIPS.Reality and #HeroAnim.BASIC_CLIPS.Reality == 2, "a left and right flick")
		check(HeroAnim.PATH_CLIPS.Reality ~= nil, "a fallback for new rows")
		-- icons: on their own sheet after Morph's uploaded 17
		for _, id in REALITY do
			local ic = Config.Icons.ability[id]
			check(ic ~= nil and ic[1] == SHEET, id .. " is on sheet " .. SHEET)
		end
		check(Config.Icons.sheets[SHEET].file == "icons_" .. SHEET .. ".png", "the sheet's file")
		check(Config.Icons.ability.TendrilLash[1] == 17, "Morph keeps its uploaded sheet 17")
		check(Config.Icons.ability.SonicClap[1] == 16, "Sound keeps its uploaded sheet 16")
		-- sounds (PLACEHOLDER SOUND until its own recordings)
		for _, m in { "cast", "super", "hit", "charge" } do
			check(
				SoundPick.resolve(Config, Config.Audio.paths.Reality[m]) ~= nil,
				"Reality " .. m .. " sound plays"
			)
		end
		for _, id in REALITY do
			check(Config.Audio.moves[id] ~= nil, id .. " has its own sound row")
		end
	end)

	test("Reality path: phones fit seven Mystic tabs", function()
		check(#AbilityRules.paths(Config, "Mystic") == 7, "seven Mystic paths")
		check(
			has("src/client/Ui/LoadoutScreen.luau", "#AbilityRules.paths(Config, tabsClass) > 5"),
			"seven tabs take the narrow phone layout"
		)
		local tabsW = 667 * 0.94 - 20 -- the smallest phone (iPhone SE, 667 wide); the panel is 94% wide
		check((tabsW / 7) - 6 >= Config.Ui.phone.minTap, "each tab stays tap-sized")
	end)
end
