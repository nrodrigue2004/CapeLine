-- The arsenal 4 (nate approved 03:08Z, Everything Left 801: "New weapons: a trident, a magic staff or scepter with an
-- orb, throwing cards, an oversized anime-style great blade"): the Trident, the Orb Scepter, Trick Cards and Skyrend.
-- Rack weapons for Credits (never Exotic, never Robux), five rows each as W<id><key> with Mastery opening Z X C V,
-- every move its own signature moment (Config.Fx.weaponSigs, drawn by Fx.WeaponSigFx) inside the phone budget, every
-- damaging move breaking buildings, both hands on the trident and the great blade, the part fallbacks marked
-- PLACEHOLDER ART until the meshes are imported, looks, sounds and icons. Called from tests/run.luau:
--   require("./weapons4_test")({ test = test, check = check, Config = Config })
-- ONLY="Weapons4" runs just these.

local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local WeaponRules = require("../src/shared/WeaponRules")
	local BuildingState = require("../src/shared/BuildingState")
	local FxPlan = require("../src/shared/FxPlan")
	local HeroAnim = require("../src/shared/HeroAnim")
	local W = Config.Weapons
	local F = Config.Fx
	local NEW = { 37, 38, 39, 40 }
	local NAMES = { [37] = "Trident", [38] = "Orb Scepter", [39] = "Trick Cards", [40] = "Skyrend" }

	local function src(path: string): string
		return fs.readFile(path)
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end

	test(
		"Weapons4: the Trident, Orb Scepter and Skyrend are Rack weapons for Credits, playable, never Exotic or Robux",
		function()
			for _, id in { 37, 38, 40 } do
				local w = WeaponRules.get(Config, id)
				check(w ~= nil, id .. " is listed")
				if not w then
					continue
				end
				check(w.name == NAMES[id], id .. " is the " .. NAMES[id])
				check(w.family ~= "exotic", w.name .. " is not Exotic (nate: these are Rack weapons)")
				check(w.price ~= nil and w.price > 0, w.name .. " has a Credit price at the Rack")
				check(WeaponRules.playable(Config, id), w.name .. " is playable")
				check(
					WeaponRules.freePickOk(Config, id),
					w.name .. " can be the creator's free pick like any Rack weapon"
				)
				for key, p in Config.Shop.products do
					check(
						not (p.kind == "weapon" and p.weapon == id),
						w.name .. " is never sold for Robux (" .. key .. ")"
					)
				end
			end
			check(
				WeaponRules.get(Config, 37).family == "two" and WeaponRules.get(Config, 40).family == "two",
				"two-handers"
			)
			check(WeaponRules.get(Config, 38).family == "ranged", "ranged")
			-- Trick Cards moved to the Exotic tier (nate 2026-11-23, Everything Left 875): Robux only, never the free
			-- pick, and a Rack owner keeps it
			local cards = WeaponRules.get(Config, 39)
			check(cards ~= nil and cards.family == "exotic", "Trick Cards are Exotic")
			check(cards ~= nil and cards.robux == "weaponCards", "Trick Cards are sold as weaponCards")
			local p = Config.Shop.products.weaponCards
			check(
				p ~= nil and p.kind == "weapon" and p.weapon == 39 and p.robux > 0,
				"the weaponCards product gives weapon 39"
			)
			check(not WeaponRules.freePickOk(Config, 39), "Trick Cards are never the free pick")
			check(WeaponRules.playable(Config, 39), "Trick Cards stay playable")
		end
	)

	test("Weapons4: five rows each as W<id><key>, Mastery opens Z X C V, ranks like powers", function()
		local nums = {}
		for _, id in NEW do
			local rows = W.skills[id]
			check(rows ~= nil and #rows == 5, id .. " has M1 and four skills")
			for i, key in { "M1", "Z", "X", "C", "V" } do
				local aid = "W" .. id .. key
				local row = Config.Abilities.list[aid]
				check(row ~= nil, aid .. " joins the ability table")
				if not row then
					continue
				end
				check(row.weapon == id and row.weaponKey == key, aid .. " knows its weapon and key")
				check(row.num >= 300 and row.num <= 1023, aid .. " fits the CombatUse number range")
				check(nums[row.num] == nil, aid .. " has its own number")
				nums[row.num] = true
				check(Config.Abilities.byNum[row.num] == row, aid .. " is found by number")
				check((row.cd or 0) > 0, aid .. " has a cooldown")
				check(WeaponRules.skillId(Config, id, key) == aid, aid .. " is the skill id")
				check(row.slot == (if i == 1 then "basic" else "skill"), aid .. " is in its slot")
			end
			local kit = WeaponRules.kit(Config, {}, "weapon", id, 0)
			check(kit.weapon and kit.basic == "W" .. id .. "M1", id .. ": M1 is open from the start")
			check(#kit.skills == 4 and not kit.locked[1], id .. ": Z works at once, like every weapon")
			check(kit.locked[2] and kit.locked[3] and kit.locked[4], id .. ": X C V wait for Mastery")
			local full = WeaponRules.kit(Config, {}, "weapon", id, 1e9)
			for i = 1, 4 do
				check(not full.locked[i], id .. ": Mastery opens skill " .. i)
				-- the touch buttons cast the same kit as the keys (Hud's skill buttons read kit.skills)
				check(
					WeaponRules.slotIn(full, full.skills[i]) == "skill",
					id .. ": skill " .. i .. " is castable"
				)
			end
		end
	end)

	test("Weapons4: every move has its own signature moment, drawn and inside the phone budget", function()
		local code = src("src/client/Fx/WeaponSigFx.luau")
		local seen = {}
		local L = F.lib
		for _, id in NEW do
			local shapes = {}
			for _, row in W.skills[id] do
				local sig = row.sig
				check(type(sig) == "string", NAMES[id] .. ": every row names a sig")
				if type(sig) ~= "string" then
					continue
				end
				check(seen[sig] == nil, sig .. " is used by one move only")
				seen[sig] = true
				check(table.find(FxPlan.SIGS, sig) ~= nil, sig .. " is in FxPlan.SIGS")
				local s = F.weaponSigs[sig]
				check(s ~= nil, sig .. " has a Config.Fx.weaponSigs row")
				if not s then
					continue
				end
				check(string.find(code, "SIG." .. sig .. " = function", 1, true) ~= nil, sig .. " is drawn")
				if s.hit then
					check(
						string.find(code, "HIT." .. sig .. " = function", 1, true) ~= nil,
						sig .. " has a hit drawing"
					)
				end
				for kind in s.fx do
					check(L.kinds[kind] ~= nil, sig .. ": " .. kind .. " is an effects library kind")
				end
				for kind in s.hit or {} do
					check(L.kinds[kind] ~= nil, sig .. ": hit " .. kind .. " is an effects library kind")
				end
				-- phones: the moment with hits on superTargets robots stays inside the share a super may take,
				-- and its pieces inside half the preset's piece budget a second
				for _, preset in { "low", "medium", "high" } do
					local p, n = FxPlan.sigCost(F, sig, preset, L.superTargets)
					check(p <= L.budget[preset] * L.superShare, sig .. " particles fit " .. preset)
					check(n <= L.partBudget[preset] * 0.5, sig .. " pieces fit " .. preset)
				end
				local lowP = FxPlan.sigCost(F, sig, "low", 0)
				local highP = FxPlan.sigCost(F, sig, "high", 0)
				check(lowP <= highP, sig .. " draws less on phones")
				shapes[row.shape] = (shapes[row.shape] or 0) + 1
			end
			local kinds = 0
			for _ in shapes do
				kinds += 1
			end
			check(kinds >= 3, NAMES[id] .. "'s moves use at least three different shapes (variety)")
		end
		check(#FxPlan.SIGS == 20, "twenty sigs, one per move")
		for _, name in FxPlan.SIGS do
			check(seen[name], name .. " belongs to one of the four")
		end
		-- the hooks into CombatFx: cast, impact and the area's landing
		local cfx = src("src/client/Fx/CombatFx.luau")
		check(string.find(cfx, "WeaponSigFx.cast(", 1, true) ~= nil, "CombatFx casts the sig")
		check(string.find(cfx, "WeaponSigFx.hit(", 1, true) ~= nil, "CombatFx draws the sig's hit")
		check(string.find(cfx, "WeaponSigFx.land(", 1, true) ~= nil, "CombatFx draws the sig's landing")
		check(string.find(cfx, "WeaponSigFx.init(", 1, true) ~= nil, "CombatFx starts WeaponSigFx")
		check(string.find(code, "reduceFlashing", 1, true) ~= nil, "screen moments honour Reduce flashing")
		check(
			string.find(code, "PLACEHOLDER ART", 1, true) ~= nil,
			"the part-built sigs are marked PLACEHOLDER ART"
		)
	end)

	test("Weapons4: every damaging move breaks buildings and the ground", function()
		local DS = Config.Destruction
		for _, id in NEW do
			for i, src0 in W.skills[id] do
				local key = if i == 1 then "M1" else W.keys[i - 1]
				local row = Config.Abilities.list["W" .. id .. key]
				if (row.coeff or 0) > 0 then
					check(BuildingState.abilityStruct(DS, row) > 0, row.id .. " breaks buildings")
					local hasCentre = row.at ~= "self" or row.shape ~= "field"
					local lands = BuildingState.LANDS[row.shape] == true
					check(
						lands
							or BuildingState.castStruct(row.shape, hasCentre)
							or row.tickStruct ~= nil
							or row.zapStruct ~= nil,
						row.id .. " (" .. tostring(src0.shape) .. ") hits buildings where it lands"
					)
				end
			end
		end
		-- the V moves are each weapon's showpiece: their own bigger number
		for _, id in NEW do
			local v = Config.Abilities.list["W" .. id .. "V"]
			check(BuildingState.abilityStruct(DS, v) >= 700, v.id .. " breaks a lot")
		end
	end)

	test("Weapons4: both hands on the trident and the great blade, clips for every move", function()
		check(HeroAnim.TWO_HAND_WEAPON[37] == "pole", "the Trident is held two-handed like a pole")
		check(HeroAnim.TWO_HAND_WEAPON[40] == "hilt", "Skyrend is held two-handed on its hilt")
		check(
			HeroAnim.TWO_HAND_WEAPON[38] == nil and HeroAnim.TWO_HAND_WEAPON[39] == nil,
			"one-handed scepter, cards"
		)
		check(HeroAnim.ONE_HAND_MOVES.tridentHurl == true, "the off hand lets go for the trident's throw")
		check(
			Config.WeaponArt[37] and Config.WeaponArt[37].grip2 ~= nil,
			"the trident's second grip is measured"
		)
		check(
			Config.WeaponArt[40] and Config.WeaponArt[40].grip2 ~= nil,
			"the great blade's second grip is measured"
		)
		for _, id in { 37, 40 } do
			check(HeroAnim.WINDUP_WEAPON[id] ~= nil, id .. ": its wind-up keeps both hands on")
		end
		for _, id in NEW do
			local moves = HeroAnim.WEAPON_MOVES[id]
			check(moves ~= nil, NAMES[id] .. " has its moves")
			check(
				HeroAnim.holdClip(id, WeaponRules.get(Config, id).family) ~= nil,
				NAMES[id] .. " has a stance"
			)
		end
		-- the moves are their own clips (variety): no two of a weapon's skills share a clip, and every clip exists
		for _, id in NEW do
			local seen = {}
			for _, key in W.keys do
				local row = Config.Abilities.list["W" .. id .. key]
				local name = HeroAnim.castClip(row, WeaponRules.get(Config, id).family)
				check(HeroAnim.CLIPS[name] ~= nil, row.id .. " plays a real clip (" .. name .. ")")
				check(seen[name] == nil, row.id .. " has its own clip")
				seen[name] = true
			end
		end
	end)

	test("Weapons4: part fallbacks, looks, sounds and icons", function()
		local kit = src("src/shared/WeaponKit.luau")
		check(
			string.find(kit, "PLACEHOLDER ART until nate imports their meshes", 1, true) ~= nil,
			"fallbacks marked"
		)
		for _, id in NEW do
			check(string.find(kit, "[" .. id .. "] = {", 1, true) ~= nil, id .. " has a part fallback")
			local look = F.weaponLooks.weapon[id]
			check(look ~= nil and F.weaponLooks.looks[look] ~= nil, NAMES[id] .. " has its own look")
			local row = F.weaponLooks.looks[look]
			check(row and #row.words == 3, look .. " has its three comic words")
			check(F.lib.weaponElement[look] ~= nil, look .. " has an effects element")
			local a = Config.Audio.weapons[look]
			check(a ~= nil and a.cast ~= nil and a.hit ~= nil, look .. " has cast and hit sounds")
			local cell = Config.Icons.weapon[id]
			check(cell ~= nil and Config.Icons.sheets[cell[1]] ~= nil, NAMES[id] .. " has an icon cell")
		end
		local looks = {}
		for _, id in NEW do
			local look = F.weaponLooks.weapon[id]
			check(looks[look] == nil, look .. " belongs to one of the four only")
			looks[look] = true
		end
		check(has("art/icons/symbols_weapons.py", "w_skyrend"), "the icon symbols are in their own file")
		check(has("art/blender/weapons.py", "def w_trident"), "the meshes are in art/blender/weapons.py")
	end)
end
