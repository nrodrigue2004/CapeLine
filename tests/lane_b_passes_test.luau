-- Lane B's follow-ups to the missions lane's polish passes 39 to 46 (2026-11-27): the notes each pass left "For Lane
-- B" in notes/Polish Pass.md, answered here. Studio checks: notes/Tasks.md 2137, 2141 and 2144. Called from
-- tests/run.luau:
--   require("./lane_b_passes_test")({ test = test, check = check, Config = Config })
-- ONLY="Lane B passes" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local Rng = require("../src/shared/Rng")
	local GearMath = require("../src/shared/GearMath")
	local Inventory = require("../src/shared/Inventory")
	local ProfileSchema = require("../src/shared/ProfileSchema")
	local HqRules = require("../src/shared/HqRules")
	local Awakening = require("../src/shared/Awakening")
	local GuidePlan = require("../src/shared/GuidePlan")
	local AbilityRules = require("../src/shared/AbilityRules")
	local G = Config.Gear

	local function has(path: string, text: string): boolean
		return string.find(fs.readFile(path), text, 1, true) ~= nil
	end

	test(
		"Lane B passes 39: the gear card shows the stat changes, the loot toast names the piece it replaced",
		function()
			local rng = Rng.new(391)
			local a = GearMath.roll(Config, rng, "Rare", 20)
			local b = GearMath.roll(Config, rng, "Common", 20)
			b.slot = a.slot
			local deltas = GearMath.statDelta(Config, a, b)
			local sa, sb = GearMath.stats(Config, a), GearMath.stats(Config, b)
			for _, r in deltas do
				check(r[2] ~= 0 and r[2] == (sa[r[1]] or 0) - (sb[r[1]] or 0), r[1] .. ": the real change")
			end
			for i = 2, #deltas do
				check(math.abs(deltas[i - 1][2]) >= math.abs(deltas[i][2]), "biggest first")
			end
			check(#GearMath.statDelta(Config, a, a) == 0, "the same piece changes nothing")
			check(GearMath.deltaText(Config, a, a) == "", "and says nothing")
			local text = GearMath.deltaText(Config, a, b)
			check(text ~= "" and #string.split(text, ",") <= 3, "at most three stats on the card: " .. text)
			check(string.find(text, "%+%d+ %a+") ~= nil, "a gain reads +N Stat")
			local gs = "src/client/Ui/GearScreen.luau"
			check(
				has(gs, "BETTER: %s vs your %s") and not has(gs, "budget over your"),
				"the card shows stats, not budget"
			)
			check(has(gs, "elseif not now and canWear then"), "a gadget into an empty slot is BETTER too")
			-- a full stash names the piece it gave up
			local p = ProfileSchema.default()
			for _ = 1, G.stashCap do
				Inventory.add(Config, p, GearMath.roll(Config, rng, "Common", 10))
			end
			local kind, stored, dust, gone = Inventory.add(Config, p, GearMath.roll(Config, rng, "Rare", 10))
			check(kind == "replaced" and stored and dust > 0, "a better drop takes a place")
			check(
				type(gone) == "table" and Inventory.find(p, gone.id) == nil,
				"the piece it replaced comes back, gone"
			)
			local k2, _, _, g2 = Inventory.add(Config, p, GearMath.roll(Config, rng, "Common", 10))
			check(k2 == "salvaged" and g2 == nil, "a drop turned to Dust replaced nothing")
			check(
				has(
					"src/server/Services/GearService.luau",
					"dropPacket(profile, hero.level, kind, stored, dust, gone)"
				),
				"the drop packet carries it"
			)
			check(
				has("src/client/Ui/Toasts.luau", '", in place of your " .. GearScreen.pieceName(gone)'),
				"the toast names it"
			)
		end
	)

	test(
		"Lane B passes 40: fight lines, what an HQ upgrade opens, a dummy's own DPS, HQ mates on the map",
		function()
			check(has("src/client/Ui/LoadoutScreen.luau", "combat = REASONS.combat"), "a move swap says why")
			check(
				has("src/client/Ui/WeaponRack.luau", 'combat = "Not while fighting (wait 5 s)"'),
				"the rack says why"
			)
			check(
				not has("src/server/Services/CreatorService.luau", "HeroService.inCombat(hero)"),
				"the slot switch reads SafehouseService.fighting (the HQ's dummies are practice)"
			)
			local top = 0
			for lv = 2, 10 do
				if HqRules.upgradeCost(Config, lv - 1) then
					local t = HqRules.opens(Config, lv)
					check(t ~= "", "level " .. lv .. " opens something: " .. t)
					check(not string.find(t, "MVP", 1, true), "never the undrawn MVP cards")
					top = lv
				end
			end
			check(top >= 5, "every upgrade to the top level named (" .. top .. ")")
			check(string.find(HqRules.opens(Config, 3), "boss sim", 1, true) ~= nil, "level 3: the boss sim")
			check(string.find(HqRules.opens(Config, 5), "drones", 1, true) ~= nil, "level 5: the drones")
			check(
				has("src/client/Ui/HqHud.luau", "HqRules.opens(Config, (s.level or 1) + 1)"),
				"the UPGRADE row says it"
			)
			local hq = "src/server/Services/HqService.luau"
			check(has(hq, "mine.streak = HqRules.meterAdd(mine.hits"), "each dummy keeps its own meter")
			check(has(hq, "packet.dps, packet.all = best, dps"), "the best dummy's DPS, the sum beside it")
			check(has("src/client/Ui/HqHud.luau", '"DPS %s (ALL %s)   TOTAL %s"'), "the meter shows both")
			-- the meter on a 4-dummy area build: each dummy's own reading is a quarter of the sum
			local all, per = {}, { {}, {}, {}, {} }
			local s0, ps = nil, {}
			for k = 0, 19 do
				local now = k * 0.5
				for i = 1, 4 do
					s0 = HqRules.meterAdd(all, s0, now, 100, Config.Hq.dummy.window)
					ps[i] = HqRules.meterAdd(per[i], ps[i], now, 100, Config.Hq.dummy.window)
				end
			end
			local sum = HqRules.meter(all, 10, Config.Hq.dummy.window, s0)
			local one = HqRules.meter(per[1], 10, Config.Hq.dummy.window, ps[1])
			check(math.abs(sum - one * 4) <= 4, string.format("the sum is 4x one dummy (%d, %d)", sum, one))
			local sq = "src/server/Services/SquadService.luau"
			check(
				has(sq, 'hero.scene == "hq"') and has(sq, "HqRules.heroDoor(Config, world)"),
				"an HQ mate at the door"
			)
		end
	)

	test(
		"Lane B passes 41 and 42: the COMBO! hint only where a combo pays, squad split and share lines",
		function()
			local spot = { x = 0, y = 0, z = 0 }
			local reach = Config.Abilities.combos.foeReach
			local near = { { x = reach - 1, y = 0, z = 0 } }
			local far = { { x = reach + 1, y = 0, z = 0 } }
			check(Awakening.hintPays(Config, spot, near, false, false), "a robot in reach: shown")
			check(not Awakening.hintPays(Config, spot, far, false, false), "none in reach: hidden")
			check(not Awakening.hintPays(Config, spot, {}, false, false), "a safehouse with no foes: hidden")
			check(not Awakening.hintPays(Config, spot, near, true, false), "never at the HQ")
			check(Awakening.hintPays(Config, spot, {}, false, true), "flagged: another player may be the foe")
			check(not Awakening.hintPays(Config, nil, near, false, false), "no open combo, no hint")
			local hud = "src/client/Ui/Hud.luau"
			check(
				has(hud, "hint = Awakening.hintPays(") and has(hud, "WorldFx.bossFocus()"),
				"the Hud asks it, boss too"
			)
			local toasts = "src/client/Ui/Toasts.luau"
			check(has(toasts, "local function splitNote()"), "the split's grace")
			check(
				has(toasts, '"You were removed from the squad" .. splitNote()')
					and has(toasts, '"Your squad split up" .. splitNote()')
					and has(toasts, '"%s left the squad%s"'),
				"on the kicked, split and left lines"
			)
			check(Config.Squad.splitGrace > 0, "a grace to name")
			check(
				has("src/server/Services/ContractService.luau", 'share = if mate then "squad" else "helper"'),
				"a share"
			)
			check(
				has(toasts, '"SQUAD SHARE   "') and has(toasts, '"HELPER SHARE   "'),
				"its toast says whose"
			)
		end
	)

	test(
		"Lane B passes 43 and 44: the super's POWERS line waits for its points, TOO DEEP, a dazed Diver, calm givers",
		function()
			local A = Config.Abilities
			local at, need = A.superLevel, A.superRankPoints[1]
			local line, _, pts = GuidePlan.powerAt(Config, at, at - 1, math.huge, need - 1)
			check(pts == need, "short of points: the super's slot waits for " .. tostring(need))
			check(line ~= "powerSlot" and line ~= "powerBoth", "and no slot line now: " .. tostring(line))
			local line2, _, pts2 = GuidePlan.powerAt(Config, at, at - 1, math.huge, need)
			check(pts2 == nil and (line2 == "powerSlot" or line2 == "powerBoth"), "with the points: said now")
			local line3, _, pts3 = GuidePlan.powerAt(Config, at, at - 1, math.huge)
			check(pts3 == nil and line3 == line2, "without points: as before")
			local gc = "src/client/Controllers/GuideClient.luau"
			check(
				has(gc, "GuidePlan.powerAt(Config, data.level, from, credits(), freePoints())")
					and has(gc, "if freePoints() < p.pts then"),
				"GuideClient passes the free points and holds the line"
			)
			-- 44: the boss bar says why a hit from under the Leviathan does nothing
			local lev = nil
			for _, b in Config.Boss.bosses do
				if b.below then
					lev = b
				end
			end
			check(lev ~= nil, "a boss with a reach under it")
			check(
				has("src/client/Ui/WorldHud.luau", "pos.Y < s.y - def.below"),
				"TOO DEEP on the bar, BossSim's rule"
			)
			check(has("src/client/Ui/WorldHud.luau", '"TOO DEEP: swim up to hit it"'), "the line")
			-- a stalled Diver reads dazed
			local diver = Config.Enemies.Diver
			check(diver and diver.sea and diver.fair and diver.fair.stagger > 0, "the Diver stalls on a hit")
			local er = "src/client/Controllers/EnemyRenderer.luau"
			check(
				has(er, "local flags = drawnFlags(body, now)")
					and has(er, "body.dazedUntil = now + freeze + fair.stagger"),
				"the device draws its stall as a stun"
			)
			-- the open Deep's sea robots leave a swimmer at an underwater giver be
			check(Config.SideQuests.deepCalm >= Config.SideQuests.range, "the calm covers the talk range")
			check(
				has("src/server/Services/EnemyService.luau", "EnemyService.seaCalm(h.x, h.y, h.z)")
					and has("src/server/Services/SideQuestService.luau", "table.insert(deepGivers, pos)"),
				"the ambient sweep asks it"
			)
		end
	)

	test(
		"Lane B passes 45 and 46: incident levels, the boss alert's change of plans, quiet rank 2s, AWAKEN's share",
		function()
			local wh = "src/client/Ui/WorldHud.luau"
			check(
				has(wh, '"%s  LV %d%s  %dm"') and has(wh, "local tough = lv > mine + IC.newHero.gap"),
				"an incident marker names its level, TOUGH past the new-hero gap"
			)
			check(Config.Incidents.newHero.gap > 0, "a gap to read")
			local bs = "src/server/Services/BossService.luau"
			check(
				has(bs, "alertedNum, alertedAt = B.bosses[id].num, startAt")
					and has(bs, '{ id = "bossSoon", num = num, minutes = m, changed = true }'),
				"a promise that swaps a named boss tells the city at once"
			)
			check(
				has("src/client/Ui/Toasts.luau", '"CHANGE OF PLANS: %s RISES IN %d MINUTES!"'),
				"and the toast says so"
			)
			check(
				has("src/client/Ui/Hud.luau", '"AWAKENING %d%%"')
					and has("src/client/Ui/Hud.luau", "st.meter / maxM"),
				"the AWAKEN bar reads its share of whatever the max is"
			)
			-- rank 2 on the skills it changes nothing on: the card asks a second tap
			local function changes(a: any, b: any): boolean
				for k, v in a do
					local w = b[k]
					if k == "rank" then
						continue -- the rank itself
					elseif type(v) == "number" and w ~= v then
						return true
					elseif type(v) == "table" and type(w) == "table" then
						for i, x in v do
							if type(x) == "number" and w[i] ~= x then
								return true
							end
						end
					end
				end
				return false
			end
			local quiet, loud = 0, 0
			for id, row in Config.Abilities.list do
				if row.slot == "skill" and not AbilityRules.isWeapon(row) then
					local one = AbilityRules.effective(Config, id, 1, nil)
					local two = AbilityRules.effective(Config, id, 2, nil)
					if changes(one, two) then
						loud += 1
					else
						quiet += 1
					end
				end
			end
			check(
				quiet >= 20 and loud >= 50,
				string.format("rank 2 quiet on %d skills, a change on %d", quiet, loud)
			)
			local ls = "src/client/Ui/LoadoutScreen.luau"
			check(
				has(ls, "not changes(eff, AbilityRules.effective(Config, id, rank + 1, h.mods[id]))")
					and has(ls, "Tap again to rank up.")
					and has(ls, "Kit.settle() -- nothing was sent"),
				"the card asks first, and its button comes back"
			)
		end
	)
end
