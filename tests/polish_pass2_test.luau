-- The second polish pass (2026-11-23; nate: "there is just soemthing wrong with this game", "it just lacks so much
-- polish"): one test per rough edge fixed in the open-world loop, PvP zones, Downed, travel and the first hour's
-- drops. The list is notes/Polish Pass.md ("Second pass"). Called from tests/run.luau:
--   require("./polish_pass2_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 2" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local Rng = require("../src/shared/Rng")
	local LootTable = require("../src/shared/LootTable")
	local MissionRules = require("../src/shared/MissionRules")
	local Travel = require("../src/shared/Travel")
	local ControlRules = require("../src/shared/ControlRules")
	local BossMath = require("../src/shared/BossMath")
	local IncidentPlan = require("../src/shared/IncidentPlan")
	local ContractPlan = require("../src/shared/ContractPlan")

	local function src(path: string): string
		return fs.readFile(path)
	end
	local function has(text: string, needle: string): boolean
		return string.find(text, needle, 1, true) ~= nil
	end
	local SV = "src/server/Services/"

	---------------------------------------------------------------------------
	-- Drops in the first hour
	---------------------------------------------------------------------------

	test("Polish pass 2 #1: a boss's Epic pity waits below the Epic gate (never spent on a Rare)", function()
		local gate = Config.Gear.tierLevel.Epic
		local rng = Rng.new(11)
		local pity = { epic = Config.Loot.pity.epic - 1, legendary = 0 }
		for _ = 1, 40 do
			local out = LootTable.roll(Config, rng, "bossParticipant", { level = gate - 8, pity = pity })
			for _, tier in out do
				check(tier ~= "Epic" and tier ~= "Legendary", "below the gate a boss piece is Rare at most")
			end
		end
		check(pity.epic == Config.Loot.pity.epic - 1, "the pity did not move below the gate: " .. pity.epic)
		-- at the gate the next boss is the pity's Epic
		local low = {
			next = function()
				return 0.0
			end,
			int = function(_, a)
				return a
			end,
		}
		local out = LootTable.roll(Config, low, "bossParticipant", { level = gate, pity = pity })
		check(out[1] == "Epic", "at the gate the 5th boss in a row gives its Epic")
		check(pity.epic == 0, "and the pity resets")
	end)

	test("Polish pass 2 #2: an MVP's Legendary pity waits below the Legendary gate", function()
		local gate = Config.Gear.tierLevel.Legendary
		local high = {
			next = function()
				return 0.99
			end,
			int = function(_, a)
				return a
			end,
		}
		local pity = { epic = 0, legendary = Config.Loot.pity.legendary - 1 }
		for _ = 1, 5 do
			local out = LootTable.roll(Config, high, "bossMvp", { level = gate - 5, pity = pity })
			check(out[1] ~= "Legendary", "no Legendary below the gate")
		end
		check(
			pity.legendary == Config.Loot.pity.legendary - 1,
			"the Legendary pity stood still: " .. pity.legendary
		)
		local out = LootTable.roll(Config, high, "bossMvp", { level = gate, pity = pity })
		check(out[1] == "Legendary", "the pity's Legendary at the gate")
	end)

	test("Polish pass 2 #3: a new hero's incident clears give gear at 30% below level 10", function()
		local inc = Config.Loot.sources.incident
		check(inc.rookie ~= nil and inc.rookie.below == 10, "Config.Loot.sources.incident.rookie")
		check(LootTable.chance(inc, 3) == inc.rookie.chance, "level 3 uses the rookie chance")
		check(LootTable.chance(inc, 10) == inc.chance, "level 10 is back on the table's chance")
		local rng = Rng.new(Rng.hash(3, 99))
		local got = 0
		for _ = 1, 10000 do
			if #LootTable.roll(Config, rng, "incident", { level = 3, noPity = true }) > 0 then
				got += 1
			end
		end
		check(math.abs(got / 10000 - inc.rookie.chance) < 0.015, "about 30% over 10,000 clears: " .. got)
		-- six clears in the first half hour: at most about 1 in 8 new heroes see no piece (was about 1 in 2)
		check((1 - inc.rookie.chance) ^ 6 < 0.13, "six clears rarely give nothing")
		local rows = LootTable.infoRows(Config)
		local shown = false
		for _, row in rows do
			if row[1] == inc.name and has(row[2], "below level 10") then
				shown = true
			end
		end
		check(shown, "the Loot Info screen shows the rookie chance")
	end)

	---------------------------------------------------------------------------
	-- The open world: spawns, holds, sites
	---------------------------------------------------------------------------

	test("Polish pass 2 #4: an open-world squad's robot never comes down inside a hero", function()
		local clear = Config.Story.spawnClear
		-- a hero standing right on robot 1's ring spot
		local a, r = 0, 16
		local hx, hz = math.cos(a) * r, math.sin(a) * r
		local x, z = MissionRules.clearRing(0, 0, a, r, { { hx, hz } }, clear)
		check(math.sqrt((x - hx) ^ 2 + (z - hz) ^ 2) >= clear, "slid round the ring clear of the hero")
		check(
			math.abs(math.sqrt(x * x + z * z) - r) < 1e-6,
			"still on the site's ring (a nest stays on its roof)"
		)
		local px, pz = MissionRules.clearRing(0, 0, a, r, {}, clear)
		check(math.abs(px - r) < 1e-6 and math.abs(pz) < 1e-6, "no heroes: the old ring spot")
		-- heroes all round: the roomiest spot, never the one on top of a hero
		local ring = {}
		for i = 0, 11 do
			table.insert(ring, { math.cos(i * math.pi / 6) * r, math.sin(i * math.pi / 6) * r })
		end
		local bx, bz = MissionRules.clearRing(0, 0, 0, r, { ring[1] }, 1000)
		check(math.sqrt((bx - ring[1][1]) ^ 2 + (bz - ring[1][2]) ^ 2) > r, "the roomiest is across the ring")
		check(
			has(src(SV .. "SiteKit.luau"), "MissionRules.clearRing(pos.X, pos.Z, a, r, avoid"),
			"SiteKit.squad uses it"
		)
	end)

	test("Polish pass 2 #13: an incident's hold ring counts only heroes who see it", function()
		local heroes = { { id = 1, side = "hero" }, { id = 2, side = "villain" }, { id = 3 } }
		local vigil = IncidentPlan.holders("hero", heroes)
		check(#vigil == 2 and vigil[1].id == 1 and vigil[2].id == 3, "the Vigil's ring: heroes only")
		local synd = IncidentPlan.holders("villain", heroes)
		check(#synd == 1 and synd[1].id == 2, "the Syndicate's ring: villains only")
		check(
			has(src(SV .. "IncidentService.luau"), "IncidentPlan.holders(inc.side"),
			"IncidentService holds with it"
		)
	end)

	test("Polish pass 2 #17: a Drone Sweep never sits one squad short", function()
		check(ContractPlan.sweepShort(5, 2, 3) == 0, "all out")
		check(ContractPlan.sweepShort(5, 2, 1) == 2, "two squads never came")
		check(ContractPlan.sweepShort(5, 5, 0) == 0, "done")
		local s = src(SV .. "ContractService.luau")
		check(
			has(s, "ContractPlan.sweepShort(def.goal, r.saved.got, #r.squads)"),
			"stepRun puts missing squads out"
		)
		check(
			has(s, "if next(set) ~= nil then\n\t\t\t\ttable.insert(r.squads, set)"),
			"an empty squad is not kept"
		)
	end)

	test("Polish pass 2 #18: a carried citizen is set down when the carrier fast travels", function()
		check(
			has(src(SV .. "SiteKit.luau"), "hero.alive and not hero.traveling and HeroService.position(hero)"),
			"carryStep lets go on a flight"
		)
	end)

	test(
		"Polish pass 2 #19 #21: incidents, contract sites and anchored events stay out of PvP zones",
		function()
			check(has(src(SV .. "FlagService.luau"), "function FlagService.pvpZone("), "FlagService.pvpZone")
			check(
				has(src(SV .. "IncidentService.luau"), "FlagService.pvpZone(spot.x, spot.z)"),
				"incident spots"
			)
			check(
				has(src(SV .. "ContractService.luau"), "not FlagService.pvpZone(p.X, p.Z)"),
				"contract sites"
			)
			check(
				has(src(SV .. "EventService.luau"), "not IncidentService.pvpZone(p.X, p.Z)"),
				"event anchors"
			)
		end
	)

	test(
		"Polish pass 2 #10: the Contract Board shows a new day's x2 (the day rolls when it opens)",
		function()
			local s = src(SV .. "ContractService.luau")
			local at = string.find(s, "local function view(player: Player)", 1, true) :: number
			local body = string.sub(s, at, at + 400)
			check(has(body, "ProfileSchema.rollDay(profile, os.time())"), "view rolls the day first")
		end
	)

	test("Polish pass 2 #16: sunken caches keep their cooldown through a rejoin", function()
		local s = src(SV .. "UnderwaterService.luau")
		check(not has(s, "opened[hero.id] = nil"), "the cooldowns are not wiped when the hero is removed")
		check(Config.Deep.caches.cooldown >= 600, "a cooldown worth keeping")
	end)

	---------------------------------------------------------------------------
	-- The world boss
	---------------------------------------------------------------------------

	test("Polish pass 2 #12: the boss timer goes out as soon as it moves", function()
		check(BossMath.timerMoved(100, 100.4) == false, "under a second: no resend")
		check(BossMath.timerMoved(400, 100), "pulled in for a new hero: sent")
		check(BossMath.timerMoved(0, 900), "a new wait after a fight: sent")
		check(
			has(src(SV .. "BossService.luau"), "BossMath.timerMoved(sentStart, startAt)"),
			"BossService sends it"
		)
	end)

	---------------------------------------------------------------------------
	-- PvP zones, Downed, revive
	---------------------------------------------------------------------------

	test("Polish pass 2 #7: a control point's hourly pay cap holds through a rejoin", function()
		local ledger = {}
		local cap = Config.Control.pay.perHour
		for i = 1, cap do
			check(ControlRules.payable(Config, ledger, 1000 + i), "take " .. i .. " pays")
			table.insert(ledger, 1000 + i)
		end
		check(not ControlRules.payable(Config, ledger, 1100), "the cap")
		local s = src(SV .. "ControlService.luau")
		check(has(s, "paid[player.UserId]"), "the ledger is by user id")
		check(not has(s, "paid[player] = nil"), "and not dropped when the player leaves")
	end)

	test("Polish pass 2 #8: a hero nobody can hit never holds a control point", function()
		check(
			has(src(SV .. "ControlService.luau"), "and not FlagService.safe(hero)"),
			"safe heroes are not counted"
		)
	end)

	test("Polish pass 2 #9: the Crater's +50% Renown only while PvP is really on", function()
		check(
			has(src(SV .. "EconomyService.luau"), 'GetAttribute("InCrater") and player:GetAttribute("Pvp")'),
			"InCrater and flagged"
		)
	end)

	test("Polish pass 2 #15: a hero Downed in the Crater stays in it", function()
		check(
			has(src(SV .. "FlagService.luau"), "(hero.alive or hero.downed == true) and not hero.scene"),
			"FlagService's tick keeps a Downed hero where they fell"
		)
	end)

	test("Polish pass 2 #11: a Downed member stands up when a camera beat, talk or choice starts", function()
		check(MissionRules.standOnScene("scene", true), "scene")
		check(
			MissionRules.standOnScene("talk", true) and MissionRules.standOnScene("choice", true),
			"talk, choice"
		)
		check(not MissionRules.standOnScene("defeat", true), "never in a fight")
		check(not MissionRules.standOnScene("scene", false), "only the Downed")
		check(
			has(src(SV .. "DeathService.luau"), "function DeathService.standUp(hero: any): boolean"),
			"standUp"
		)
		check(
			has(src(SV .. "MissionService.luau"), "MissionRules.standOnScene(k, h.downed == true)"),
			"startStep"
		)
	end)

	---------------------------------------------------------------------------
	-- Travel and respawns
	---------------------------------------------------------------------------

	test("Polish pass 2 #6: falling out of the world sets the hero down at a safehouse", function()
		local below = Config.World.fallCatch.below
		check(below < Config.Deep.trench.floor - 20, "under the Trench's floor")
		check(below > -500, "over Roblox's part kill")
		check(Travel.fellOut(Config.World, below - 1), "below: fell out")
		check(not Travel.fellOut(Config.World, Config.Deep.trench.floor + 3), "on the Trench floor: fine")
		local s = src(SV .. "SafehouseService.luau")
		check(has(s, "local function fallPass()") and has(s, "task.wait(0.1)"), "a 10 Hz fall check")
	end)

	test("Polish pass 2 #5 #20: respawns honour the pick without a death spot, never a stale one", function()
		local s = src(SV .. "SafehouseService.luau")
		check(
			has(s, "local defeated = died ~= nil or lost[hero.id] == true"),
			"a defeat with no spot still counts"
		)
		check(has(s, "if defeated and pick and Travel.has(c.safehouses, pick) then"), "the pick is used")
		check(has(s, "chosen[hero.id] = nil -- (polish pass 2)"), "a pocket respawn drops the pick")
		-- no death spot: the last chosen safehouse (Travel.respawnAt without a spot)
		local houses = { [1] = { x = 0, z = 0 }, [4] = { x = 500, z = 0 } }
		check(Travel.respawnAt(houses, Travel.add(0, 4), 4, 1) == 4, "the last chosen one")
	end)

	test("Polish pass 2 #14: fast travel while Downed says why", function()
		check(has(src(SV .. "BeaconService.luau"), 'reason = "downed"'), "BeaconService answers")
		check(has(src("src/client/Controllers/TravelClient.luau"), 'downed = "Not while Downed"'), "the line")
	end)
end
