-- The eighteenth polish pass (2026-11-26): team-up combos as a real part of playing together. Pass 17's leftovers: (1)
-- every one of the 28 paths combos (families: the archetypes with the Elemental split in its sky and ground halves; the
-- 10 named pairs stay the specials; two of the same path make Twin Surge), (2) the combo's reward pays today (street
-- work x1.25 for 10 s, a small one-time Renown bonus capped per hour), (3) the SUPER button's calm combo hint (ring
-- and "COMBO!" chip) and (4) the form timer under SUPER. The rules run as plain data; the HUD runs headless
-- (tests/uisim.luau) on touch, pad and PC. The list is notes/Polish Pass.md ("Eighteenth pass"); the Studio checks are
-- notes/Tasks.md 2350-2399. Called from tests/run.luau:
--   require("./polish_pass18_test")({ test = test, check = check, Config = Config, place = process.args[1] })
-- ONLY="Polish pass 18" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local Awakening = require("../src/shared/Awakening")
	local FxPlan = require("../src/shared/FxPlan")
	local Progress = require("../src/shared/Progress")
	local A = Config.Abilities
	local CB = A.combos
	local SETS = A.sets

	local cache: { [string]: string } = {}
	local function src(path: string): string
		if not cache[path] then
			cache[path] = fs.readFile(path)
		end
		return cache[path]
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end
	local SV = "src/server/Services/"
	local CS = SV .. "CombatService.luau"
	local ES = SV .. "EconomyService.luau"
	local HS = SV .. "HeroService.luau"
	local CC = "src/client/Controllers/CombatClient.luau"
	local HUD = "src/client/Ui/Hud.luau"

	local function use(hero: number, set: string, t: number, x: number?): any
		return { hero = hero, set = set, x = x or 0, y = 0, z = 0, t = t }
	end

	---------------------------------------------------------------------------
	-- (1) Every path combos
	---------------------------------------------------------------------------

	test("Polish pass 18 #1: every one of the 28 paths is in a family and has combo partners", function()
		check(#SETS == 28, "28 paths (" .. #SETS .. ")")
		for _, set in SETS do
			local fam = CB.familyOf[set]
			check(fam ~= nil and table.find(CB.familyOrder, fam) ~= nil, set .. " has a family")
			local partners = 0
			for _, other in SETS do
				if other ~= set and Awakening.comboFor(Config, set, other) then
					partners += 1
				end
			end
			check(partners == #SETS - 1, set .. " combos with every other path (" .. partners .. ")")
			local same = Awakening.comboFor(Config, set, set)
			check(same == CB.same, set .. " + " .. set .. " = Twin Surge")
		end
		for set in CB.familyOf do
			check(table.find(SETS, set) ~= nil, set .. " in familyOf is a real path")
		end
	end)

	test("Polish pass 18 #2: every combo resolves deterministically, the named pairs win", function()
		for _, a in SETS do
			for _, b in SETS do
				local ab, ba = Awakening.comboFor(Config, a, b), Awakening.comboFor(Config, b, a)
				check(ab ~= nil and ab == ba, a .. " + " .. b .. " resolves the same either way")
			end
		end
		for _, p in CB.pairs do
			check(Awakening.comboFor(Config, p.sets[1], p.sets[2]) == p, p.name .. " stays the special")
		end
		check(#CB.pairs == 10, "the 10 named pairs kept")
		-- through the book as the server notes them: the same two paths make the same combo in either order
		for _, pairPaths in
			{ { "Fire", "Mind" }, { "Gale", "Beast" }, { "Mimic", "Morph" }, { "Light", "Light" } }
		do
			local a, b = pairPaths[1], pairPaths[2]
			local b1 = Awakening.comboBook()
			Awakening.noteSuper(Config, b1, use(1, a, 0))
			local r1 = Awakening.noteSuper(Config, b1, use(2, b, 1))
			local b2 = Awakening.comboBook()
			Awakening.noteSuper(Config, b2, use(1, b, 0))
			local r2 = Awakening.noteSuper(Config, b2, use(2, a, 1))
			check(r1 ~= nil and r1 == r2, a .. " + " .. b .. " through the book, either order")
		end
		local self = Awakening.comboBook()
		Awakening.noteSuper(Config, self, use(1, "Fire", 0))
		check(Awakening.noteSuper(Config, self, use(1, "Fire", 1)) == nil, "a hero never pairs with itself")
	end)

	test("Polish pass 18 #3: one numbered list of combos, the named pairs keep 1-10", function()
		local rows = Awakening.comboRows(Config)
		local nf = #CB.familyOrder
		check(#rows == 10 + 1 + nf * (nf + 1) / 2, "10 named + Twin Surge + 21 families (" .. #rows .. ")")
		for i, p in CB.pairs do
			check(rows[i] == p and Awakening.comboIndex(Config, p) == i, p.name .. " keeps its number")
		end
		local ids, names = {}, {}
		for i, row in rows do
			check(Awakening.comboRow(Config, i) == row, "row " .. i .. " by its number")
			check(not ids[row.id] and not names[row.name], row.id .. " unique")
			ids[row.id], names[row.name] = true, true
		end
		check(Awakening.comboRow(Config, nil) == nil and Awakening.comboRow(Config, 99) == nil, "no row")
	end)

	test(
		"Polish pass 18 #4: every combo's effect uses existing shapes, statuses and looks, in band",
		function()
			local STATUS = {
				slow = true,
				stun = true,
				root = true,
				knockup = true,
				pull = true,
				blind = true,
				knockback = true,
			}
			local maxSpecial, sumSpecial = 0, 0
			for _, p in CB.pairs do
				maxSpecial = math.max(maxSpecial, p.coeff)
				sumSpecial += p.coeff
			end
			local sumFam, nFam = 0, 0
			for i, row in Awakening.comboRows(Config) do
				check(row.radius >= 12 and row.radius <= 20, row.id .. " radius 12-20")
				check(
					row.coeff >= 1.2 and row.coeff <= 3.0,
					row.id .. " coeff inside the named pairs' 1.2-3.0"
				)
				check(row.status == nil or STATUS[row.status], row.id .. " an existing status")
				if row.status and row.status ~= "pull" then
					check((row.statusDur or 0) > 0 and row.statusDur <= 3, row.id .. " a short status")
				end
				if row.status == "slow" then
					check(row.slow and row.slow > 0 and row.slow <= 0.5, row.id .. " slow share")
				end
				if row.status == "knockback" then
					check(row.knock and row.knock <= 16, row.id .. " knockback distance")
				end
				if i > #CB.pairs then
					check(row.coeff <= 2.4, row.id .. " under the strongest specials")
					sumFam += row.coeff
					nFam += 1
					local look = Awakening.comboLook(row, "Fire")
					check(look ~= nil and table.find(SETS, look) ~= nil, row.id .. " looks like a path")
					check(
						Config.Fx.lib.setElement[look :: string] ~= nil,
						row.id .. " has FxPlan's element for " .. tostring(look)
					)
					check(FxPlan.elementOf(Config.Fx.lib, look) ~= nil, row.id .. " FxLib burst element")
				end
			end
			check(sumFam / nFam <= sumSpecial / #CB.pairs, "the families average no more than the specials")
			check(maxSpecial <= 3.0, "the specials unchanged")
			check(Awakening.comboLook(CB.same, "Tide") == "Tide", "Twin Surge wears the caster's own path")
			check(Awakening.comboLook(CB.pairs[1], "Volt") == nil, "the named pairs keep the caster's colour")
		end
	)

	test(
		"Polish pass 18 #5: the combo blast keeps PvP's super rule and the server numbers every row",
		function()
			check(has(CS, "combo = true,"), "a combo blast counts as a super on a flagged player (60%)")
			check(has(CS, "r.x = Awakening.comboIndex(Config, pair)"), "every row's number on the record")
			check(has(CS, "knock = pair.knock"), "a knockback family combo's throw")
			check(has(CC, "Awakening.comboRow(Config, r.x)"), "the device reads any row by its number")
			check(has(CC, "local look = Awakening.comboLook(pair, row.set)"), "drawn in its look")
			check(
				has("src/client/Fx/CombatFx.luau", "CombatFx.nova(center, radius, style, color, true, look)"),
				"FxLib"
			)
		end
	)

	---------------------------------------------------------------------------
	-- (2) The reward pays
	---------------------------------------------------------------------------

	test("Polish pass 18 #6: the combo window pays street work x1.25 for 10 s, nothing else", function()
		local rw = CB.reward
		check(rw.mult == 1.25 and CB.bonusTime == 10, "+25% for 10 s")
		for action in rw.actions do
			check(Config.Economy.earn[action] ~= nil, action .. " is a real reward")
			check(Awakening.comboPay(Config, action, 10, 5) == 1.25, action .. " inside the window")
			check(Awakening.comboPay(Config, action, 10, 10.1) == 1, action .. " after it")
			check(Awakening.comboPay(Config, action, nil, 5) == 1, action .. " with no combo")
		end
		for _, action in { "mission", "bossParticipant", "bossMvp" } do
			check(Awakening.comboPay(Config, action, 10, 5) == 1, action .. " is never raised")
		end
		check(has(ES, "function EconomyService.comboPay("), "EconomyService.comboPay")
		check(
			has(ES, "credits, renown = EconomyService.comboPay(player, action, credits, renown)"),
			"reward()"
		)
		check(
			has(SV .. "IncidentService.luau", 'EconomyService.comboPay(player, "incident"'),
			"incident clears"
		)
		check(has(SV .. "ContractService.luau", 'EconomyService.comboPay(player, "contract"'), "contracts")
		check(has(CS, "partner.comboBonusUntil = now + A.combos.bonusTime"), "both heroes in it")
		check(not has(CS, "M3 pays it"), "the unpaid note is gone")
	end)

	test("Polish pass 18 #7: the one-time Renown bonus is small and capped per hour", function()
		local rw = CB.reward
		for _, level in { 1, 10, 25, 40, 50 } do
			local bonus = Awakening.comboRenown(Config, level)
			local _, incident = Progress.earn(Config, "incident", level, nil)
			check(
				bonus > 0 and bonus <= incident,
				"level " .. level .. ": " .. bonus .. " <= an incident's " .. incident
			)
		end
		local ledger = {}
		for i = 1, rw.perHour do
			check(Awakening.comboRenownOk(Config, ledger, i * 60), "combo " .. i .. " pays")
		end
		check(not Awakening.comboRenownOk(Config, ledger, rw.perHour * 60 + 30), "past the cap: no Renown")
		check(#ledger == rw.perHour, "a refusal is not written")
		check(Awakening.comboRenownOk(Config, ledger, 60 + rw.hour), "an hour after the first, one more")
		check(not Awakening.comboRenownOk(Config, ledger, 61 + rw.hour), "and the cap again")
		-- a long session: at most perHour an hour however often two friends combo (every 20 s for 3 hours)
		local farm, paid = {}, 0
		for t = 0, 3 * 3600, 20 do
			if Awakening.comboRenownOk(Config, farm, t) then
				paid += 1
			end
		end
		check(
			paid <= rw.perHour * 4,
			"farming 3 hours pays at most " .. rw.perHour * 4 .. " (" .. paid .. ")"
		)
		check(
			has(CS, "local comboLedger: { [number]: { number } } = {}"),
			"a ledger per user id (rejoins keep it)"
		)
		check(has(CS, "Awakening.comboRenownOk(Config, ledger, now)"), "the cap checked")
		check(
			has(CS, "EconomyService.addRenown(player, Awakening.comboRenown(Config, h.level or 1))"),
			"paid"
		)
		check(has(CS, "return -- bots are paid nothing"), "bots paid nothing")
	end)

	---------------------------------------------------------------------------
	-- (3) The hint and (4) the form timer
	---------------------------------------------------------------------------

	test("Polish pass 18 #8: the combo hint's rule: in the window, in reach, your super ready", function()
		local open = { t = 10, x = 0, y = 0, z = 0 }
		local near = { x = 10, y = 0, z = 0 }
		check(Awakening.comboHint(Config, open, 11, near, true), "a super 10 studs away 1 s ago, yours ready")
		check(not Awakening.comboHint(Config, open, 11, near, false), "yours cooling: no hint")
		check(not Awakening.comboHint(Config, open, 10 + CB.window + 0.1, near, true), "past the window")
		check(
			not Awakening.comboHint(Config, open, 11, { x = CB.distance + 1, y = 0, z = 0 }, true),
			"too far"
		)
		check(not Awakening.comboHint(Config, nil, 11, near, true), "nothing open")
		check(has(CC, "function CombatClient.comboHint(): boolean"), "the device's hint")
		check(
			has(CC, 'row.slot == "super" and r.o then\n\t\t\t\tnoteOpenSuper(r.a, r.o)'),
			"others' supers noted"
		)
		check(has(CC, 'other:GetAttribute("Pvp") == true'), "not a PvP opponent's")
		check(has(CC, "comboOpen = nil -- the hint's super paired"), "the hint goes once it paired")
		check(has(HUD, "buildSuperExtras(super)"), "built on the SUPER button")
		check(not has(HUD, 'Toasts.show({ id = "combo'), "never a toast")
	end)

	test("Polish pass 18 #9: a timed form tells the device when it ends", function()
		check(has(HS, 'player:SetAttribute("FormEnds", Workspace:GetServerTimeNow() + duration)'), "FormEnds")
		check(has(HS, 'player:SetAttribute("FormDur", duration)'), "FormDur")
		local _, n = string.gsub(src(HS), 'SetAttribute%("FormEnds", nil%)', "")
		check(n >= 2, "cleared when it runs out and when it ends early (" .. n .. ")")
		check(has(HUD, "elseif State.awakened() then"), "the Awakening's power-up form times too")
	end)

	test("Polish pass 18 #10: the hint and the form timer on touch, pad and PC (headless HUD)", function()
		if not T.place then
			return
		end
		local roblox = require("@lune/roblox")
		local UiSim = require("./uisim")
		local trees = UiSim.load(roblox.deserializePlace(fs.readFile(T.place)))
		local DEV = {
			{ name = "iPhone SE", w = 667, h = 375, top = 58, left = 0, right = 0, bottom = 0, touch = true },
			{
				name = "iPhone 14",
				w = 844,
				h = 390,
				top = 58,
				left = 47,
				right = 47,
				bottom = 0,
				touch = true,
			},
			{
				name = "Pad 1080p",
				w = 1920,
				h = 1080,
				top = 36,
				left = 0,
				right = 0,
				bottom = 0,
				gamepad = true,
			},
			{ name = "PC 1366", w = 1366, h = 768, top = 36, left = 0, right = 0, bottom = 0 },
		}
		local PARTS = { ComboRing = true, ComboChip = true, FormTimer = true }
		for _, d in DEV do
			local sim = UiSim.new(trees, d)
			local Input = sim:require("Client.Controllers.InputController")
			sim:run("InputController", Input.init)
			local CombatClient = sim:require("Client.Controllers.CombatClient")
			sim:run("Hud", sim:require("Client.Ui.Hud").init)
			if d.gamepad then
				Input.device = "gamepad"
				sim:run("pad", function()
					Input.DeviceChanged:Fire("gamepad")
				end)
			end
			local hud = sim.playerGui:FindFirstChild("Hud")
			local super = hud and hud:FindFirstChild("Super", true)
			check(super ~= nil, d.name .. ": the SUPER button")
			if not super then
				continue
			end
			for part in PARTS do
				check(super:FindFirstChild(part) ~= nil, d.name .. ": " .. part .. " on SUPER")
			end
			-- quiet with nothing open
			sim:renderFrame(1 / 60)
			check(
				not super.ComboRing.Visible and not super.ComboChip.Visible,
				d.name .. ": no hint by default"
			)
			check(not super.FormTimer.Visible, d.name .. ": no timer without a form")
			-- a nearby super open and a 12 s form running (Lane B after polish pass 41: the hint shows only where a
			-- combo pays, so a robot stands in reach of the open combo's spot)
			CombatClient.comboHint = function()
				return true
			end
			CombatClient.comboSpot = function()
				return { x = 0, y = 0, z = 0 }
			end
			local EnemyRenderer = sim:require("Client.Controllers.EnemyRenderer")
			EnemyRenderer.each = function()
				return { roblox.Vector3.new(5, 0, 0) }
			end
			super.Visible = true
			sim.player:SetAttribute("FormEnds", os.clock() + 6)
			sim.player:SetAttribute("FormDur", 12)
			sim:renderFrame(1 / 60)
			check(super.ComboRing.Visible, d.name .. ": the ring pulses")
			check(super.ComboChip.Visible and super.ComboChip.Text == "COMBO!", d.name .. ": the chip")
			check(super.FormTimer.Visible, d.name .. ": the form timer")
			local fill = super.FormTimer:FindFirstChild("Fill")
			check(fill ~= nil and math.abs(fill.Size.X.Scale - 0.5) < 0.05, d.name .. ": half the form left")
			-- the parts lay out on screen, clear of other buttons, readable
			local issues = sim:issues({ only = { Hud = true }, safe = true })
			for _, issue in issues do
				for part in PARTS do
					if string.find(issue, part, 1, true) then
						check(false, d.name .. ": " .. issue)
					end
				end
			end
			-- after the combo: the pay window's chip
			CombatClient.comboHint = function()
				return false
			end
			sim.player:SetAttribute("ComboBonus", os.clock() + 8)
			sim:renderFrame(1 / 60)
			check(not super.ComboRing.Visible, d.name .. ": the ring goes")
			check(
				super.ComboChip.Visible and super.ComboChip.Text == "COMBO +25%",
				d.name .. ": the pay chip"
			)
			for _, e in sim.errors do
				check(false, d.name .. ": " .. tostring(e))
			end
		end
	end)
end
