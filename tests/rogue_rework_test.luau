-- The Rogue rework (2026-11-21; nate: "For rogue maybe we go trickster, marksman, engineer." and "I think rogue class
-- needs to have conjured up weapons.", then the "Mix" pick): Gunslinger (id kept) is shown as Marksman, Gadgeteer as
-- Engineer and Shadow as Trickster; every Rogue path fights with weapons conjured out of energy. Checked here:
--   * the names: setName, every move's new name, the kept ids, mods and capstones renamed, original
--   * the budgets the other tests hold: basics stay basics, cooldowns and coefficients in range, the charge-up count
--   * Shared.RogueRules: Weak Spot's crits, the construct and decoy caps, Railbreaker's trench, the cloak link, the
--     conjured weapon each move draws and how long it stays
--   * the supers: crazy damage and destruction that breaks buildings and ground
--   * the wiring (CombatService, StealthService, HeroService, CombatClient), every move's own look, cast clip and
--     icon, the two-handed rifle clips' clean elbows and wrists, and phones
-- Called from tests/run.luau: require("./rogue_rework_test")({ test = test, check = check, Config = Config })
-- ONLY="Rogue rework" runs just these.

local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local AbilityRules = require("../src/shared/AbilityRules")
	local BuildingState = require("../src/shared/BuildingState")
	local FxPlan = require("../src/shared/FxPlan")
	local HeroAnim = require("../src/shared/HeroAnim")
	local RogueRules = require("../src/shared/RogueRules")
	local A = Config.Abilities
	local DS = Config.Destruction

	local function has(path: string, needle: string): boolean
		return string.find(fs.readFile(path), needle, 1, true) ~= nil
	end

	-- id -> the new shown name (the ids stay)
	local PATHS = {
		Gunslinger = {
			shown = "Marksman",
			moves = {
				{ "TwinPistols", "Light Rifle" },
				{ "RecoilJump", "Grapple Shot" },
				{ "Ricochet", "Bank Shot" },
				{ "TrickShot", "Pierce Shot" },
				{ "BulletTime", "Smoke and Scope" },
				{ "GrenadeRoll", "Flare Roll" },
				{ "DeadeyeMark", "Weak Spot" },
				{ "HighNoon", "Railbreaker" },
			},
		},
		Gadgeteer = {
			shown = "Engineer",
			moves = {
				{ "WristBlaster", "Rivet Driver" },
				{ "Hoverboard", "Light Bridge" },
				{ "TurretDrop", "Sentry Construct" },
				{ "GrappleYank", "Hook-Shot" },
				{ "ShockMines", "Piston Fist" },
				{ "FixItDrone", "Drone Buddy" },
				{ "HoloDecoy", "Shield Dome" },
				{ "MechSuit", "Lightforge Mech" },
			},
		},
		Shadow = {
			shown = "Trickster",
			moves = {
				{ "KunaiThrow", "Trick Knives" },
				{ "ShadowStep", "Switcheroo" },
				{ "SmokeBomb", "Vanishing Act" },
				{ "ShadowClones", "Mirror Clones" },
				{ "ChainSickle", "Chain Blade" },
				{ "NightMark", "Wild Card" },
				{ "WallRunStrike", "Card Trap" },
				{ "Eclipse", "Hall of Mirrors" },
			},
		},
	}
	local OLD = {
		"Twin Pistols",
		"Recoil Jump",
		"Ricochet",
		"Trick Shot",
		"Bullet Time",
		"Grenade Roll",
		"Deadeye Mark",
		"High Noon",
		"Wrist Blaster",
		"Hoverboard",
		"Turret Drop",
		"Grapple Yank",
		"Shock Mines",
		"Fix-It Drone",
		"Holo Decoy",
		"Mech Suit",
		"Kunai Throw",
		"Shadow Step",
		"Smoke Bomb",
		"Shade Clones",
		"Chain Sickle",
		"Night Mark",
		"Wall Run Strike",
		"Eclipse",
		-- the old mods and capstones
		"Big Recoil",
		"Long Hop",
		"Triple Jump",
		"Heavy Round",
		"Quick Draw",
		"Split Shot",
		"Long Moment",
		"Wide Moment",
		"Fan the Hammer",
		"Big Grenade",
		"Cluster Grenade",
		"Five Crits",
		"Long Mark",
		"Steady Aim",
		"Wide Draw",
		"Last Word",
		"Long Board",
		"Turbo",
		"Shock Board",
		"Long Battery",
		"Twin Barrel",
		"Slowing Rounds",
		"Long Line",
		"Dizzy Yank",
		"Clothesline",
		"Wide Field",
		"Long Fuse",
		"Big Boom",
		"Big Drone",
		"Fast Fix",
		"Zapper",
		"Long Holo",
		"Loud Holo",
		"Exploding Holo",
		"Eject Blast",
		"Long Step",
		"Quiet Step",
		"Fourth Step",
		"Thick Smoke",
		"Choking Smoke",
		"Third Clone",
		"Long Clones",
		"Clone Burst",
		"Long Chain",
		"Hooked Blade",
		"Reap",
		"Quick Mark",
		"Spreading Mark",
		"Deep Mark",
		"Long Run",
		"Heavy Strike",
		"Return Run",
		"Wide Night",
		"Total Eclipse",
	}
	-- mods kept on purpose (shared across every super, or reworded the same): never counted as stale
	local KEEP = { ["Quick Charge"] = true, ["Long Line"] = true, ["Thick Smoke"] = true }

	local function each(fn: (string, string, string) -> ())
		for set, p in PATHS do
			for _, e in p.moves do
				fn(e[1], e[2], set)
			end
		end
	end

	test("Rogue rework: Marksman, Engineer and Trickster, every id kept, every move renamed", function()
		for set, p in PATHS do
			check(A.setName[set] == p.shown, set .. " shows as " .. p.shown)
			check(table.find(A.sets, set) ~= nil, set .. ": the id stays")
			check(table.find(Config.Classes.Rogue.paths, set) ~= nil, p.shown .. " stays the Rogue's")
			check(A.starter[set] ~= nil, set .. ": starter skills by id")
			for _, id in A.starter[set] do
				check(A.list[id] ~= nil and A.list[id].set == set, set .. " starts with its own " .. id)
			end
		end
		local names = {}
		local slots = {}
		each(function(id, name, set)
			local row = A.list[id]
			check(row ~= nil and row.set == set, id .. " is still " .. set .. "'s")
			if not row then
				return
			end
			check(row.name == name, id .. " shows as " .. name .. " (" .. tostring(row.name) .. ")")
			check(not names[row.name], name .. " is one move's name")
			names[row.name] = true
			slots[set] = slots[set] or { basic = 0, skill = 0, super = 0 }
			slots[set][row.slot] += 1
			local low = string.lower(row.name)
			for _, bad in { "naruto", "jutsu", "kunai", "deadshot", "hawkeye", "gambit", "iron man", "joker" } do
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
					if not KEEP[part.name] then
						for _, old in OLD do
							check(part.name ~= old, id .. "'s " .. part.name .. " is renamed")
						end
					end
				end
			end
			if (row.coeff or 0) > 0 or (row.endCoeff or 0) > 0 or (row.dropCoeff or 0) > 0 then
				check(BuildingState.abilityStruct(DS, row) > 0, id .. " breaks buildings")
			end
		end)
		for set, s in slots do
			check(s.basic == 1 and s.skill == 6 and s.super == 1, set .. ": a basic, 6 skills, a super")
		end
		-- the stealth link: the class-wide cloak stays the class's, Vanishing Act only links to it
		check(Config.Stealth.rogue.cloak.cooldown > 0, "Shadowcraft's cloak keeps its own cooldown")
		check(A.list.SmokeBomb.cloakLink == true, "Vanishing Act links to the cloak")
		check(
			A.list.ShadowStep.decoy ~= nil and A.list.ShadowStep.decoyAt == "origin",
			"Switcheroo leaves a decoy"
		)
	end)

	test("Rogue rework: the budgets hold (basics, cooldowns, coefficients, the charge-up count)", function()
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
		-- Ricochet gave its charge-up to the Mimic path's Blade Arms (2026-11-21); Trick Shot keeps it (a spec example)
		for _, id in { "TrickShot", "GrappleYank", "ChainSickle" } do
			check(A.list[id].charge ~= nil, id .. " keeps its charge-up")
		end
		each(function(id, _, _)
			local row = A.list[id]
			check(row.pts ~= nil, id .. " has its points")
			if row.slot == "basic" then
				check((row.coeff or 0) <= 1.0 and (row.cd or 0) <= 1, id .. " stays a basic")
				check(row.pts == 0, id .. " costs nothing")
			elseif row.slot == "skill" then
				check(row.cd >= 6 and row.cd <= 24, id .. " cooldown in range (" .. row.cd .. ")")
				check((row.coeff or 0) <= 2.0, id .. " coefficient in range")
			else
				check(
					row.cd >= 60 and row.cd <= 120 and row.pts == A.superPts,
					id .. " super cooldown in range"
				)
			end
		end)
	end)

	test(
		"Rogue rework: Weak Spot, the construct and decoy caps, the trench, the cloak link (RogueRules)",
		function()
			-- Weak Spot
			local mark = RogueRules.newMark(A.list.DeadeyeMark, 7, 100)
			check(
				mark ~= nil and mark.hero == 7 and mark.untilT == 100 + A.list.DeadeyeMark.weakSpot,
				"a mark"
			)
			check(
				RogueRules.weakMult(mark, 7, 101) == 1 + A.list.DeadeyeMark.weakBonus,
				"its marker crits, harder"
			)
			check(RogueRules.weakMult(mark, 8, 101) == nil, "only for the hero who marked it")
			check(RogueRules.weakMult(mark, 7, 200) == nil, "only while it shows")
			check(RogueRules.weakMult(nil, 7, 101) == nil, "no mark, no crit")
			check(RogueRules.newMark(A.list.Ricochet, 7, 0) == nil, "other moves mark nothing")
			-- constructs: per hero, then per server, the oldest first
			local cfg = Config.Combat.rogue
			check(
				cfg.constructsPerHero >= 2 and cfg.constructsServer <= Config.Combat.maxFields,
				"construct caps"
			)
			check(cfg.decoysPerHero >= 2 and cfg.decoysServer > 0, "decoy caps")
			local h1, h2 = { id = 1 }, { id = 2 }
			local cons = { construct = true }
			local fields = {}
			for _ = 1, cfg.constructsPerHero do
				table.insert(fields, { hero = h1, eff = cons })
			end
			table.insert(fields, 1, { hero = h1, eff = { construct = false } })
			check(
				RogueRules.evictConstruct(fields, 1, cfg) == 2,
				"the hero's oldest construct goes, never a plain field"
			)
			check(RogueRules.evictConstruct(fields, 2, cfg) == nil, "another hero still has room")
			local full = {}
			for i = 1, cfg.constructsServer do
				table.insert(full, { hero = { id = 100 + i }, eff = cons })
			end
			check(RogueRules.evictConstruct(full, 2, cfg) == 1, "a full server drops its oldest construct")
			local _ = h2
			local decoys = {}
			for i = 1, cfg.decoysPerHero do
				table.insert(decoys, { id = -i, owner = 5 })
			end
			table.insert(decoys, 1, { id = -99 }) -- a minion's stand-in: no owner, never counted
			check(RogueRules.evictDecoy(decoys, 5, cfg) == 2, "the owner's oldest decoy goes")
			check(RogueRules.evictDecoy(decoys, 6, cfg) == nil, "others keep theirs")
			-- the trench
			local pts = RogueRules.trenchPoints(0, 0, 0, 120, 0, 0, A.list.HighNoon.trench)
			check(
				#pts == A.list.HighNoon.trench and pts[#pts][1] == 120 and pts[1][1] > 0,
				"points down the line"
			)
			-- the cloak link
			local cloakTime = Config.Stealth.rogue.cloak.time
			check(RogueRules.vanishTime(3, cloakTime) == 3, "the vanish's time")
			check(RogueRules.vanishTime(99, cloakTime) == cloakTime, "never past the cloak's own")
			-- the conjured weapons: every Rogue move conjures one; nothing else does
			local CJ = Config.Fx.conjure
			each(function(id, _, _)
				local kind = RogueRules.conjureKind(CJ, A.list[id])
				check(kind ~= nil and kind ~= "flash", id .. " conjures a weapon (" .. tostring(kind) .. ")")
				check(RogueRules.holdTime(CJ, A.list[id]) > 0, id .. " keeps it a moment")
			end)
			check(RogueRules.conjureKind(CJ, A.list.BladeSlash) == "flash", "Blade: the summon flash only")
			check(RogueRules.conjureKind(CJ, A.list.ZapBolt) == nil, "other classes conjure nothing")
			check(
				RogueRules.holdTime(CJ, A.list.HighNoon) > RogueRules.holdTime(CJ, A.list.TwinPistols),
				"the railgun stays longer than a shot"
			)
		end
	)

	test("Rogue rework: the supers are crazy damage that breaks buildings and ground", function()
		for set, p in PATHS do
			local sid, best = nil, 0
			for _, e in p.moves do
				local row = A.list[e[1]]
				if row.slot == "super" then
					sid = e[1]
				elseif row.slot == "skill" then
					local f = AbilityRules.effective(Config, e[1], 1)
					best = math.max(
						best,
						(f.coeff or 0) + (f.endCoeff or 0) + (f.dropCoeff or 0) + (f.delayCoeff or 0)
					)
				end
			end
			local sup = AbilityRules.effective(Config, sid, 1)
			local total = if sup.tick and sup.duration
				then sup.coeff * (sup.duration / sup.tick) + (sup.endCoeff or 0)
				else sup.coeff
			check(
				total > best * 2,
				string.format("%s out-damages any %s skill by far (%.1f vs %.1f)", sid, set, total, best)
			)
			check(
				BuildingState.abilityStruct(DS, A.list[sid]) >= DS.superStruct * (DS.superStructMult or 1),
				sid .. " has a super's destruction"
			)
		end
		check(A.list.HighNoon.trench >= 4 and A.list.HighNoon.shape == "line", "Railbreaker tears a trench")
		check(
			(A.list.MechSuit.tickStruct or 0) > 0 and A.list.MechSuit.structAtEnd,
			"the mech cracks the street"
		)
		check(
			(A.list.Eclipse.tickStruct or 0) > 0 and A.list.Eclipse.structAtEnd,
			"the hall wrecks the block"
		)
		check(
			A.list.TrickShot.through and (A.list.TrickShot.structDmg or 0) >= 1000,
			"Pierce Shot breaks the wall"
		)
		check((A.list.ShockMines.structDmg or 0) >= 1000, "Piston Fist caves walls in")
		check(
			A.list.TrickShot.pierce and A.list.HighNoon.pierce,
			"Pierce Shot and Railbreaker go on through walls"
		)
		local CastPlan = require("../src/shared/CastPlan")
		local wall = { -- a wall 20 studs ahead; a robot behind it
			rayDist = function(_, _, _, _, _, _, max)
				return math.min(20, max)
			end,
			los = function()
				return false
			end,
			groundY = function()
				return 0
			end,
		}
		local robot = { { id = 1, x = 0, y = 2, z = -40, r = 2 } }
		local f = AbilityRules.effective(Config, "TrickShot", 1)
		local p = CastPlan.build(f, 0, 2, 0, 0, 0, -1, 1, robot, wall) :: any
		check(#p.hits == 1 and p.ez <= -70, "Pierce Shot hits the robot behind the wall")
		check(A.list.NightMark.delayStruct == true, "Wild Card's burst cracks the wall")
	end)

	test("Rogue rework: the server wiring (CombatService, StealthService, HeroService)", function()
		local cs = "src/server/Services/CombatService.luau"
		for _, needle in
			{
				"RogueRules.weakMult(",
				"RogueRules.newMark(",
				"RogueRules.evictConstruct(",
				"RogueRules.trenchPoints(",
				"CombatService.cloakHook(hero",
				"eff.delayStruct",
				"weakSpots[id] = nil",
			}
		do
			check(has(cs, needle), "CombatService: " .. needle)
		end
		check(
			has("src/server/Services/StealthService.luau", "CombatService.cloakHook = StealthService.vanish"),
			"linked"
		)
		check(has("src/server/Services/StealthService.luau", "RogueRules.vanishTime("), "the vanish's time")
		check(has("src/server/Services/HeroService.luau", "RogueRules.evictDecoy("), "decoys capped")
		check(has("src/client/Controllers/CombatClient.luau", "ConjureFx.result("), "the conjures hooked")
	end)

	test("Rogue rework: every move looks, moves and shows as its own (and phones)", function()
		local M = Config.FxMoves
		local F = Config.Fx
		local cfx = fs.readFile("src/client/Fx/CombatFx.luau")
		for set, p in PATHS do
			local flairs, hits, trails = {}, {}, {}
			for _, e in p.moves do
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
			local _ = set
		end
		check(
			F.lib.setElement.Gunslinger == "photon" and F.lib.elements.photon ~= nil,
			"Marksman's own particles"
		)
		check(F.lib.setElement.Gadgeteer == "hardlight" and F.lib.elements.hardlight ~= nil, "Engineer's own")
		check(F.lib.setElement.Shadow == "illusion" and F.lib.elements.illusion ~= nil, "Trickster's own")
		check(
			F.paths.Gunslinger.super.look == "railbreaker"
				and F.paths.Gadgeteer.super.look == "lightforge"
				and F.paths.Shadow.super.look == "mirrorhall",
			"new supers"
		)
		for _, name in { "railbreaker", "lightforge", "mirrorhall" } do
			check(table.find(FxPlan.SUPERS, name) ~= nil, name .. " is a super look")
			check(
				string.find(cfx, "SUPER." .. name .. " = function", 1, true) ~= nil,
				"CombatFx draws " .. name
			)
		end
		for _, name in { "lightrifle", "blueprint", "flourish", "scopelens", "piston", "dome", "vanish" } do
			check(table.find(FxPlan.CASTS, name) ~= nil, name .. " is a cast")
			check(
				string.find(cfx, "CAST." .. name .. " = function", 1, true) ~= nil,
				"CombatFx draws CAST." .. name
			)
		end
		-- no real guns: the Marksman's shots are light, not the Blender bullet
		check(F.paths.Gunslinger.head == "lightround", "the Marksman fires light")
		-- the conjured look: ForceField and Neon panels, a summon flash, a fade; per-frame work profiled
		local cj = fs.readFile("src/client/Fx/ConjureFx.luau")
		for _, needle in
			{
				"PLACEHOLDER ART",
				"FrameProf.wrap(",
				"AbilityFx.kit()",
				"Enum.Material.ForceField",
				"WeldConstraint",
			}
		do
			check(string.find(cj, needle, 1, true) ~= nil, "ConjureFx: " .. needle)
		end
		check(
			string.find(cfx, "hardLight(pieces", 1, true) ~= nil,
			"the sentry, drone and board are hard light"
		)
		check(
			string.find(fs.readFile("src/client/Fx/FormFx.luau"), "Enum.Material.ForceField", 1, true) ~= nil,
			"the Lightforge Mech is hard light, not metal"
		)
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
		-- the rifle's two-handed clips: elbows soft and never folded past the stock, no wrist turn at all
		-- (nate: arms got twisted on two-handed animations)
		for _, clip in
			{ "lightRifle", "lightRifleB", "bankShot", "pierceShot", "weakSpot", "railbreaker", "smokeScope" }
		do
			local c = HeroAnim.CLIPS[clip]
			check(c ~= nil, clip .. " exists")
			if c then
				for _, j in { "RightWrist", "LeftWrist" } do
					check(c.joints[j] == nil, clip .. ": no " .. j .. " turn")
				end
				for _, j in { "RightElbow", "LeftElbow" } do
					for _, k in c.joints[j] or {} do
						check(k[2] >= 0 and k[2] <= 75, string.format("%s %s %d in range", clip, j, k[2]))
					end
				end
				for _, k in c.joints.RightShoulder or {} do
					check(
						math.abs(k[3]) <= 10 and math.abs(k[4]) <= 40,
						clip .. ": the stock arm is not twisted"
					)
				end
			end
		end
		-- icons: a fresh sheet after the uploaded ones, every reworked move on it
		local IC = Config.Icons
		each(function(id, _, _)
			check(IC.ability[id] ~= nil and IC.ability[id][1] == 14, id .. " has its new icon")
		end)
		check(IC.sheets[14].id ~= 0, "sheet 14 is uploaded (icons_14, 2026-11-21)")
		-- phones: every move sits in an ordinary slot (a tap button, aim from the stick); others' weapons and the
		-- constructs draw fewer on phones
		each(function(id, _, _)
			local row = A.list[id]
			check(row.slot == "basic" or row.slot == "skill" or row.slot == "super", id .. " sits in a slot")
		end)
		local order = Config.Presets.order
		for _, t in
			{ F.conjure.maxNear, F.constructs.domePanels, F.constructs.hallMirrors, F.constructs.trapCards }
		do
			for i = 2, #order do
				check(t[order[i - 1]] <= t[order[i]], "phones draw no more than PCs")
			end
			check(t.low <= 6, "a phone's count stays small")
		end
	end)
end
