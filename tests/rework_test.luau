-- The Space and Soul rework (2026-11-21; nate: "Spirit abilites are kinda lame." and "For mystic we can go dark,
-- time, space, reality, soul.", then the "Mix" pick): Gravity (id Pulse) is shown as Space and Spirit as Soul, ids
-- kept so saves, loadouts, analytics and the evil twin never move. Checked here:
--   * the names: setName, every move's new name, the kept ids and numbers, mods and capstones renamed, original
--   * the budgets the other tests hold: basics stay basics, cooldowns and coefficients in range, the charge-up count
--   * Soul (Shared.SoulRules): Soul Fire's start and spread, the Spectral Double's share (never a tick, a copy of a
--     copy or PvP), Soul Harvest's heal and count, the Colossus's feed
--   * Space (Shared.PortalRules): which end a hero stands in, where it comes out (never back inside), the lockout, a
--     swallowed robot shot's new target; Pocket Dimension's lift
--   * the supers: crazy damage and destruction that breaks buildings and ground
--   * the wiring (CombatService, PortalService, EnemyService), every move's own look, cast clip and icon, and phones
-- Called from tests/run.luau: require("./rework_test")({ test = test, check = check, Config = Config })
-- ONLY="Rework" runs just these.

local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local AbilityRules = require("../src/shared/AbilityRules")
	local BuildingState = require("../src/shared/BuildingState")
	local FxPlan = require("../src/shared/FxPlan")
	local HeroAnim = require("../src/shared/HeroAnim")
	local SoulRules = require("../src/shared/SoulRules")
	local PortalRules = require("../src/shared/PortalRules")
	local Status = require("../src/shared/Status")
	local A = Config.Abilities
	local DS = Config.Destruction

	local function has(path: string, needle: string): boolean
		return string.find(fs.readFile(path), needle, 1, true) ~= nil
	end

	-- id -> the new shown name (the ids stay)
	local SPACE = {
		{ "PushWave", "Star Shards" },
		{ "Pull", "Fold Strike" },
		{ "Float", "Portal Gate" },
		{ "GravityWell", "Wormhole" },
		{ "Repulse", "Rift Burst" },
		{ "Weightless", "Zero Point" },
		{ "Crush", "Pocket Dimension" },
		{ "Singularity", "Black Rift" },
	}
	local SOUL = {
		{ "GuardianJab", "Phantom Palm" },
		{ "SpiritRide", "Out of Body" },
		{ "GuardianRush", "Spectral Double" },
		{ "SoulChains", "Soul Chains" },
		{ "WardTotem", "Soul Fire" },
		{ "GuardianShield", "Soul Harvest" },
		{ "SpiritSwap", "Core Rip" },
		{ "AscendedGuardian", "Soul Colossus" },
	}
	local OLD = {
		"Push Wave",
		"Pull",
		"Float",
		"Gravity Well",
		"Repulse",
		"Weightless",
		"Crush",
		"Singularity",
		"Guardian Jab",
		"Spirit Ride",
		"Guardian Rush",
		"Ward Totem",
		"Guardian Shield",
		"Spirit Swap",
		"Ascended Guardian",
	}

	local function each(fn: (string, string, string) -> ())
		for _, e in SPACE do
			fn(e[1], e[2], "Pulse")
		end
		for _, e in SOUL do
			fn(e[1], e[2], "Spirit")
		end
	end

	test("Rework: Gravity shows as Space and Spirit as Soul, every id kept, every move renamed", function()
		check(A.setName.Pulse == "Space" and A.setName.Spirit == "Soul", "the shown path names")
		check(table.find(A.sets, "Pulse") ~= nil and table.find(A.sets, "Spirit") ~= nil, "the ids stay")
		check(table.find(Config.Classes.Mystic.paths, "Spirit") ~= nil, "Soul stays the Mystic's")
		check(A.starter.Pulse ~= nil and A.starter.Spirit ~= nil, "starter skills by id")
		local names = {}
		local slots =
			{ Pulse = { basic = 0, skill = 0, super = 0 }, Spirit = { basic = 0, skill = 0, super = 0 } }
		each(function(id, name, set)
			local row = A.list[id]
			check(row ~= nil and row.set == set, id .. " is still " .. set .. "'s")
			if not row then
				return
			end
			check(row.name == name, id .. " shows as " .. name .. " (" .. tostring(row.name) .. ")")
			check(not names[row.name], name .. " is one move's name")
			names[row.name] = true
			slots[set][row.slot] += 1
			local low = string.lower(row.name)
			for _, bad in { "jojo", "stand", "bankai", "domain expansion", "doctor", "strange", "shinigami" } do
				check(string.find(low, bad, 1, true) == nil, id .. " is original")
			end
			if row.slot ~= "basic" then
				check(row.mods and #row.mods == 2 and row.cap ~= nil, id .. " has 2 mods and a capstone")
				for r = 1, 5 do
					for m = 1, 2 do
						check(
							AbilityRules.effective(Config, id, r, m) ~= nil,
							id .. " rank " .. r .. " mod " .. m
						)
					end
				end
				for _, part in { row.mods[1], row.mods[2], row.cap } do
					for _, old in OLD do
						check(part.name ~= old, id .. "'s " .. part.name .. " is renamed")
					end
				end
			end
			if (row.coeff or 0) > 0 or (row.endCoeff or 0) > 0 then
				check(BuildingState.abilityStruct(DS, row) > 0, id .. " breaks buildings")
			end
		end)
		for _, set in { "Pulse", "Spirit" } do
			local s = slots[set]
			check(s.basic == 1 and s.skill == 6 and s.super == 1, set .. ": a basic, 6 skills, a super")
		end
		-- Gravity's fun lifting stays as one move (Zero Point), and Soul Chains kept its name and its charge
		check(A.list.Weightless.name == "Zero Point", "the lifting lives on")
		check(A.list.SoulChains.charge ~= nil and A.list.Repulse.charge ~= nil, "the two charge-ups stay")
	end)

	test("Rework: the budgets hold (basics, cooldowns, coefficients, the charge-up count)", function()
		local n = 0
		for _, row in A.list do
			if row.charge then
				n += 1
			end
		end
		check(
			n >= 22 and n <= #Config.Abilities.sets + 5,
			string.format("the charge-up count stays about 24 (%d)", n)
		)
		check(A.list.Crush.charge == nil, "Pocket Dimension charges nothing (Crush gave it up)")
		each(function(id, _, _)
			local row = A.list[id]
			if row.slot == "basic" then
				local hits = row.hits or { row.coeff }
				local sum = 0
				for _, h in hits do
					sum += h
				end
				check(sum / #hits <= 1.0 and (row.cd or 0) <= 1, id .. " stays a basic")
			elseif row.slot == "skill" then
				check(row.cd >= 6 and row.cd <= 24, id .. " cooldown in range (" .. row.cd .. ")")
				check((row.coeff or 0) <= 2.0, id .. " coefficient in range")
			else
				check(row.cd >= 60 and row.cd <= 120, id .. " super cooldown in range")
			end
		end)
	end)

	test("Rework: Soul Fire, the Spectral Double, Soul Harvest and the Colossus (SoulRules)", function()
		-- Soul Fire: the robot hit, then the chained ones, capped
		local s = SoulRules.burnStart(1, { 2, 3, 2, 4 }, 3)
		check(
			#s == 3 and s[1] == 1 and s[2] == 2 and s[3] == 3,
			"the hit robot then the chained, at most burnMax"
		)
		check(#SoulRules.burnStart(5, nil, 6) == 1, "alone it burns alone")
		local burning = { { id = 1, x = 0, y = 0, z = 0 } }
		local near = {
			{ id = 1, x = 0, y = 0, z = 0 },
			{ id = 2, x = 8, y = 0, z = 0 },
			{ id = 3, x = 4, y = 0, z = 0 },
			{ id = 4, x = 30, y = 0, z = 0 },
		}
		check(SoulRules.spreadPick(burning, near, 10, 6) == 3, "the fire jumps to the nearest")
		check(SoulRules.spreadPick(burning, { near[4] }, 10, 6) == nil, "never past its reach")
		check(SoulRules.spreadPick(burning, near, 10, 1) == nil, "never past burnMax")
		-- the double: robots' direct hits only, capped
		check(SoulRules.mirrorShare(0.35, false, false, false) == 0.35, "a share of a direct hit")
		check(SoulRules.mirrorShare(0.35, true, false, false) == 0, "never a tick")
		check(SoulRules.mirrorShare(0.35, false, true, false) == 0, "never a copy of a copy")
		check(SoulRules.mirrorShare(0.35, false, false, true) == 0, "PvP stays one hit a hit")
		check(SoulRules.mirrorShare(5, false, false, false) <= 0.75, "capped")
		check(SoulRules.mirrorShare(nil, false, false, false) == 0, "no double, no copy")
		-- the harvest
		check(SoulRules.harvestHeal(1000, 0.06, 3) == 60, "a share of max health")
		check(SoulRules.harvestHeal(1000, 0.06, 0) == 0, "only harvestMax robots a cast")
		-- the Colossus's feed
		check(SoulRules.feedMult(0.08, 0.6, 0) == 1, "no cores, no growth")
		check(math.abs(SoulRules.feedMult(0.08, 0.6, 3) - 1.24) < 1e-6, "grows with every core")
		check(math.abs(SoulRules.feedMult(0.08, 0.6, 50) - 1.6) < 1e-6, "capped at feedMax")
	end)

	test("Rework: Portal Gate's ends, exits, lockout and redirected shots (PortalRules)", function()
		local p = PortalRules.newPair({ 0, 0, 0 }, { 40, 0, 0 }, 4, 8)
		check(PortalRules.inside(p, 1, 1, 1, 1) == 1, "in end A")
		check(PortalRules.inside(p, 41, 2, 0, 1) == 2, "in end B")
		check(PortalRules.inside(p, 20, 0, 0, 1) == nil, "between, in neither")
		check(PortalRules.inside(p, 0, 30, 0, 1) == nil, "flying high over it, in neither")
		check(PortalRules.inside(p, 0, 0, 0, 9) == nil, "closed after its time")
		-- out the far end, past its rim, so it never lands back inside and bounces
		local x, y, z = PortalRules.exitPoint(p, 1, 0, 0)
		check(PortalRules.inside(p, x, y, z, 1) == nil and x > 40, "a still hero walks out past B")
		local x2, _, z2 = PortalRules.exitPoint(p, 1, 0, -20)
		check(z2 < -4 and math.abs(x2 - 40) < 1e-6, "a moving hero keeps its heading")
		local x3 = PortalRules.exitPoint(p, 2, 0, 0)
		check(x3 < 0, "and back the other way")
		check(PortalRules.ready(nil, 0), "first trip")
		check(not PortalRules.ready(5, 5 + PortalRules.LOCK * 0.5), "no ping-pong")
		check(PortalRules.ready(5, 5 + PortalRules.LOCK), "then again")
		local robots = {
			{ id = 7, x = 60, y = 0, z = 0 },
			{ id = 8, x = 45, y = 0, z = 0 },
			{ id = 9, x = -5, y = 0, z = 0 },
		}
		local t = PortalRules.redirectTarget(p, 1, robots, 40)
		check(t ~= nil and t.id == 8, "a shot into A flies out of B at the nearest robot")
		check(PortalRules.redirectTarget(p, 1, robots, 2) == nil, "none in range, it fizzles")
		-- Pocket Dimension lifts higher than a float
		local plain, pocket = Status.new(), Status.new()
		Status.apply(plain, "float", 2.5, 0, {})
		Status.apply(pocket, "float", 2.5, 0, { value = A.list.Crush.pocketLift })
		local base = Status.liftHeight(plain, 1, 6, 4)
		local deep = Status.liftHeight(pocket, 1, 6, 4)
		check(
			base == 4 and deep > base * 2,
			string.format("the pocket rides higher (%.1f vs %.1f)", deep, base)
		)
		check(A.list.Crush.pocketLift ~= nil and A.list.Crush.knockKind == "field", "and drops, no launch")
		check(A.list.Crush.pvpCC ~= nil, "a short hold on players")
	end)

	test("Rework: Black Rift and Soul Colossus are crazy damage that breaks buildings and ground", function()
		for _, pair in { { "Singularity", SPACE }, { "AscendedGuardian", SOUL } } do
			local sid = pair[1]
			local sup = AbilityRules.effective(Config, sid, 1)
			local total = sup.coeff * (sup.duration / sup.tick) + (sup.endCoeff or 0)
			local best = 0
			for _, e in pair[2] do
				local row = A.list[e[1]]
				if row.slot == "skill" then
					local f = AbilityRules.effective(Config, e[1], 1)
					best = math.max(best, (f.coeff or 0) + (f.endCoeff or 0) + (f.ripCoeff or 0))
				end
			end
			check(
				total > best * 2,
				string.format("%s out-damages any skill by far (%.1f vs %.1f)", sid, total, best)
			)
			check(
				BuildingState.abilityStruct(DS, A.list[sid]) >= DS.superStruct * (DS.superStructMult or 1),
				sid .. " has a super's destruction"
			)
			check(A.list[sid].structAtEnd == true, sid .. " wrecks the block at the end")
		end
		check((A.list.Singularity.tickStruct or 0) > 0, "the rift tears the street up the whole time")
		check(A.list.AscendedGuardian.feed ~= nil, "the Colossus grows on the cores it reaps")
		check(A.list.Repulse.structDmg >= 1000, "Rift Burst shatters walls")
	end)

	test("Rework: the server wiring (CombatService, PortalService, EnemyService)", function()
		local cs = "src/server/Services/CombatService.luau"
		for _, needle in
			{
				"SoulRules.mirrorShare(",
				"SoulRules.spreadPick(",
				"SoulRules.feedMult(",
				"CombatService.redirectHit",
				"CombatService.portalHook",
				"eff.pocketLift",
				"eff.husk",
				"eff.core",
			}
		do
			check(has(cs, needle), "CombatService: " .. needle)
		end
		local ps = "src/server/Services/PortalService.luau"
		for _, needle in
			{
				"PortalRules.inside(",
				"PortalRules.exitPoint(",
				"PortalRules.ready(",
				"PortalRules.redirectTarget(",
				"MoveGuard.reset(",
				'"MoveCorrect"',
				"CombatService.portalHook = ",
				"EnemyService.warpHook = ",
			}
		do
			check(has(ps, needle), "PortalService: " .. needle)
		end
		check(has("src/server/init.server.luau", "PortalService"), "booted")
		check(has("src/server/Services/EnemyService.luau", "EnemyService.warpHook"), "robot shots can warp")
		check(has("src/shared/EnemySim.luau", "warp = b.warp"), "the sim says which shot hit a portal")
		-- the space travel service (planets) is still its own thing
		check(has("src/server/Services/SpaceService.luau", "SpaceService"), "SpaceService untouched")
	end)

	test("Rework: every move looks, moves and shows as its own (and phones)", function()
		local M = Config.FxMoves
		local F = Config.Fx
		local cfx = fs.readFile("src/client/Fx/CombatFx.luau")
		for _, set in { "Pulse", "Spirit" } do
			local list = if set == "Pulse" then SPACE else SOUL
			local flairs, hits, trails = {}, {}, {}
			for _, e in list do
				local r = M.moves[e[1]]
				check(r ~= nil, e[1] .. " has a recipe")
				if r then
					check(not flairs[r.flair] and not hits[r.hit], e[1] .. "'s flair and hit are its own")
					flairs[r.flair], hits[r.hit] = true, true
					if r.trail then
						check(not trails[r.trail], e[1] .. "'s trail is its own")
						trails[r.trail] = true
					end
				end
			end
		end
		check(F.lib.setElement.Pulse == "cosmos" and F.lib.elements.cosmos ~= nil, "Space's own particles")
		check(F.lib.setElement.Spirit == "soul" and F.lib.elements.soul ~= nil, "Soul's own particles")
		check(
			F.paths.Pulse.super.look == "blackrift" and F.paths.Spirit.super.look == "colossus",
			"new supers"
		)
		for _, name in { "blackrift", "colossus" } do
			check(table.find(FxPlan.SUPERS, name) ~= nil, name .. " is a super look")
			check(
				string.find(cfx, "SUPER." .. name .. " = function", 1, true) ~= nil,
				"CombatFx draws " .. name
			)
		end
		for _, name in { "portal", "pocket", "spectre", "rip" } do
			check(table.find(FxPlan.CASTS, name) ~= nil, name .. " is a cast")
			check(
				string.find(cfx, "CAST." .. name .. " = function", 1, true) ~= nil,
				"CombatFx draws CAST." .. name
			)
		end
		check(
			string.find(cfx, "local heart = (SUPER :: any).singularity", 1, true) ~= nil,
			"the black hole art lives in the rift"
		)
		for _, f in { "src/client/Fx/SoulFx.luau", "src/client/Fx/RiftFx.luau" } do
			local s = fs.readFile(f)
			check(string.find(s, "PLACEHOLDER ART", 1, true) ~= nil, f .. ": placeholder art is labelled")
			check(string.find(s, "FrameProf.wrap(", 1, true) ~= nil, f .. ": per-frame work is profiled")
			check(string.find(s, "AbilityFx.kit()", 1, true) ~= nil, f .. ": parts through the effects kit")
		end
		check(has("src/client/Controllers/CombatClient.luau", "SoulFx.result("), "Soul's moments hooked")
		check(has("src/client/Controllers/CombatClient.luau", "RiftFx.result("), "Space's moments hooked")
		-- cast clips: every skill and super its own, the basics a left and right
		local seen = {}
		each(function(id, _, set)
			local row = A.list[id]
			local clip = HeroAnim.castClip(row, nil, 1)
			check(HeroAnim.CLIPS[clip] ~= nil, id .. " plays " .. clip)
			if row.slot ~= "basic" then
				check(HeroAnim.ABILITY_CLIPS[id] ~= nil, id .. " has its own cast clip")
				check(not seen[clip], id .. " does not share " .. clip)
				seen[clip] = true
			else
				check(#HeroAnim.BASIC_CLIPS[set] == 2, set .. " basic: a left and a right")
			end
		end)
		check(HeroAnim.RIDE_CLIPS.Spirit == "rideSoul", "Out of Body rides as a soul")
		-- icons: a fresh sheet after the uploaded ones (12; the arsenal 4's weapons went on 13 after it), every reworked
		-- move on it
		local IC = Config.Icons
		each(function(id, _, _)
			check(IC.ability[id] ~= nil and IC.ability[id][1] == 12, id .. " has its new icon")
		end)
		check(IC.sheets[12].id ~= 0, "sheet 12 is uploaded (icons_12, 2026-11-21)")
		-- phones: every move sits in an ordinary slot (a tap button), aim from the stick
		each(function(id, _, _)
			local row = A.list[id]
			check(row.slot == "basic" or row.slot == "skill" or row.slot == "super", id .. " sits in a slot")
		end)
	end)
end
