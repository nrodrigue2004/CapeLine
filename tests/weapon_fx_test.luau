-- Weapon effects distinctness (nate 02:36Z, Everything Left 749 and pillar 750: "Some weapons have multiple abilities
-- that look too similar and just overall like weapons across the same category have very similar looking
-- attacks/effects. Need more distinct/variety"; "Our effects and abilities and powers and attacks need to be
-- distinct, cinematic, high quality"). Every weapon 1 to 40 has its own look and every one of its five moves its own
-- signature (Config.Fx.weaponSigs, drawn by Fx.WeaponSigFx): no two moves share the same drawing + particles + cast
-- clip, a weapon's five moves never share a drawing, a category's moves never share a drawing with the same
-- particles, the V moves get their cinematic beat, all inside the phone budgets, and looks never change numbers.
-- Called from tests/run.luau:
--   require("./weapon_fx_test")({ test = test, check = check, Config = Config })
-- ONLY="Weapon fx" runs just these.

local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local FxPlan = require("../src/shared/FxPlan")
	local HeroAnim = require("../src/shared/HeroAnim")
	local W, F = Config.Weapons, Config.Fx
	local L = F.lib
	local KEYS = { "M1", "Z", "X", "C", "V" }
	local code = fs.readFile("src/client/Fx/WeaponSigFx.luau")

	local function kinds(fx: { [string]: number }?): string
		local out = {}
		for k in fx or {} do
			table.insert(out, k)
		end
		table.sort(out)
		return table.concat(out, "+")
	end

	-- every move: its row, sig, sig row and drawing
	local moves = {}
	for id = 1, 40 do
		local w = W.list[id]
		for _, key in KEYS do
			local row = Config.Abilities.list["W" .. id .. key]
			local sig = row and row.sig
			local s = sig and F.weaponSigs[sig]
			table.insert(moves, {
				id = id,
				key = key,
				family = w[2],
				row = row,
				sig = sig,
				s = s,
				draw = if sig then FxPlan.sigDraw(F, sig) else nil,
				clip = string.gsub(HeroAnim.castClip(row, w[2], 1), "@.*", ""),
			})
		end
	end

	test("Weapon fx: every weapon 1 to 40 has its own look, sounds and element", function()
		local seen = {}
		for id = 1, 40 do
			local w = W.list[id]
			local look = F.weaponLooks.weapon[id]
			check(look ~= nil, w[3] .. " names its own look")
			if not look then
				continue
			end
			check(
				seen[look] == nil,
				w[3] .. "'s look " .. look .. " is its own (not " .. tostring(seen[look]) .. "'s)"
			)
			seen[look] = w[3]
			check(FxPlan.weaponSet(F, id, w[2]) == "Weapon:" .. look, w[3] .. " draws with it")
			check(F.weaponLooks.looks[look] ~= nil, look .. " is a look row")
			check(Config.Audio.weapons[look] ~= nil, look .. " has its swing and hit sounds")
			check(L.weaponElement[look] ~= nil, look .. " has an element")
		end
		-- inside a category no two weapons share a colour
		local colours = {}
		for id = 1, 40 do
			local w = W.list[id]
			local c = F.weaponLooks.looks[F.weaponLooks.weapon[id]].color
			local k = w[2] .. ":" .. table.concat(c, ",")
			check(colours[k] == nil, w[3] .. " has its own colour in its category")
			colours[k] = true
		end
	end)

	test("Weapon fx: every move has a signature, drawn, unique, inside the phone budget", function()
		local names = {}
		for _, m in moves do
			local label = "W" .. m.id .. m.key
			check(type(m.sig) == "string", label .. " names a sig")
			check(m.s ~= nil, label .. " has a Config.Fx.weaponSigs row")
			if not m.s then
				continue
			end
			check(names[m.sig] == nil, m.sig .. " is used by one move only")
			names[m.sig] = true
			if m.id <= 36 then
				check(table.find(FxPlan.RECIPES, m.s.draw) ~= nil, m.sig .. ": its draw is in FxPlan.RECIPES")
				check(
					string.find(code, "RECIPE." .. tostring(m.s.draw) .. " = function", 1, true) ~= nil,
					m.sig .. ": RECIPE." .. tostring(m.s.draw) .. " is drawn"
				)
				local hd = m.s.hitDraw or "burst"
				check(
					string.find(code, "RHIT." .. hd .. " = function", 1, true) ~= nil,
					m.sig .. ": RHIT." .. hd
				)
			else
				check(table.find(FxPlan.SIGS, m.sig) ~= nil, m.sig .. " (the arsenal 4) is in FxPlan.SIGS")
			end
			for kind in m.s.fx do
				check(L.kinds[kind] ~= nil, m.sig .. ": " .. kind .. " is an effects library kind")
			end
			for kind in m.s.hit or {} do
				check(L.kinds[kind] ~= nil, m.sig .. ": hit " .. kind .. " is an effects library kind")
			end
			check(
				m.s.fx.spatter == nil and (m.s.hit or {}).spatter == nil,
				m.sig .. ": no splatter (no blood)"
			)
			for _, preset in { "low", "medium", "high" } do
				local p, n = FxPlan.sigCost(F, m.sig, preset, L.superTargets)
				check(p <= L.budget[preset] * L.superShare, m.sig .. " particles fit " .. preset)
				check(n <= L.partBudget[preset] * 0.5, m.sig .. " pieces fit " .. preset)
			end
			local lowP, lowN = FxPlan.sigCost(F, m.sig, "low", 0)
			local highP, highN = FxPlan.sigCost(F, m.sig, "high", 0)
			check(lowP <= highP and lowN <= highN, m.sig .. " draws less on phones")
		end
		for _, d in FxPlan.RECIPES do
			check(string.find(code, "RECIPE." .. d .. " = function", 1, true) ~= nil, d .. " has a drawing")
		end
		check(#moves == 200, "200 weapon moves")
	end)

	test("Weapon fx: no two moves share drawing + particles + clip; weapons and categories vary", function()
		local combo, byWeapon, byFamily = {}, {}, {}
		for _, m in moves do
			if not m.s then
				continue
			end
			local label = "W" .. m.id .. m.key
			local k = m.draw .. "|" .. kinds(m.s.fx) .. "|" .. m.clip
			check(
				combo[k] == nil,
				label .. " and " .. tostring(combo[k]) .. " share drawing + particles + clip"
			)
			combo[k] = label
			byWeapon[m.id] = byWeapon[m.id] or {}
			check(
				byWeapon[m.id][m.draw] == nil,
				label .. ": its weapon's moves each draw differently (" .. m.draw .. ")"
			)
			byWeapon[m.id][m.draw] = true
			local fk = m.family .. "|" .. m.draw .. "|" .. kinds(m.s.fx)
			check(
				byFamily[fk] == nil,
				label .. " and " .. tostring(byFamily[fk]) .. " (one category) share drawing and particles"
			)
			byFamily[fk] = label
		end
		-- inside a weapon the four skills also differ in shape or clip (a different silhouette and pose)
		for id = 1, 40 do
			local clips = {}
			for _, key in { "Z", "X", "C", "V" } do
				local c = HeroAnim.castClip(Config.Abilities.list["W" .. id .. key], W.list[id][2], 1)
				check(clips[c] == nil, W.list[id][3] .. " " .. key .. " has its own pose")
				clips[c] = true
			end
		end
	end)

	test("Weapon fx: the V moves get their cinematic beat, looks never change numbers", function()
		for id = 1, 36 do
			local v = Config.Abilities.list["W" .. id .. "V"]
			local s = F.weaponSigs[v.sig]
			check(s and s.cine == true, v.id .. " cuts to impact frames on its first hit")
		end
		check(
			string.find(code, 'ImpactFrameFx.cut("crit"', 1, true) ~= nil,
			"the cut goes through ImpactFrameFx"
		)
		check(string.find(code, "CameraController.shake(", 1, true) ~= nil, "with a camera shake")
		check(string.find(code, "x.mine", 1, true) ~= nil, "on your own casts only")
		check(string.find(code, "reduceFlashing", 1, true) ~= nil, "screen moments honour Reduce flashing")
		-- the sig rows carry looks only: no combat field rides on them
		local COMBAT =
			{ "coeff", "cd", "range", "radius", "cone", "width", "status", "structDmg", "knock", "hits" }
		for name, s in F.weaponSigs do
			for _, f in COMBAT do
				check(s[f] == nil, name .. " carries no " .. f .. " (looks only)")
			end
		end
		-- the Exotic weapons (Robux) draw like the rest: their moves' numbers sit with the families' (a sidegrade)
		for id = 32, 36 do
			for _, key in KEYS do
				local row = Config.Abilities.list["W" .. id .. key]
				check((row.coeff or 0) <= 3.5, row.id .. " is no stronger for its new look")
			end
		end
		check(
			string.find(code, "PLACEHOLDER ART", 1, true) ~= nil,
			"the part-built sigs are marked PLACEHOLDER ART"
		)
	end)
end
