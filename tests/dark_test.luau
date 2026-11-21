-- The Dark path (Mystic, 2026-11-21; nate: "For mystic we can go dark, time, space, reality, soul."). Checked here:
--   * 8 original abilities numbered 161 to 168 on the Mystic (its sixth path, the 21st): a basic, 6 skills with 2
--     mods and a capstone, a super; every damaging move breaks buildings and ground; Nightfall out-damages any skill
--     by far and its giant hand wrecks the block at the end; the charge-up count stays in the spec's range
--   * the shadow soldiers reuse the minion system (Config.Minions kinds shade and inkbone, Shared.MinionRules,
--     MinionService, Fx.MinionFx): inside the per-hero and server budgets, they hit robots only
--   * Shared.DarkRules: dark zones (solo keys, capped list), Umbra Walk's longer reach from shade, the drain's caps,
--     fear's flight direction; EnemySim: a frightened robot runs from the dread and holds its fire
--   * PvP: fear only slows a player, holds under pvpCC, a small capped drain
--   * the server wiring (DarkService, CombatService, StealthService), every move's own look, cast clip, icon and
--     sound; phones: the dusk is one ColorCorrection, every move a tap slot, pieces through the effects budget
-- Called from tests/run.luau: require("./dark_test")({ test = test, check = check, Config = Config })
-- ONLY="Dark path" runs just these.

local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local AbilityRules = require("../src/shared/AbilityRules")
	local ProfileSchema = require("../src/shared/ProfileSchema")
	local CreatorRules = require("../src/shared/CreatorRules")
	local BuildingState = require("../src/shared/BuildingState")
	local FxPlan = require("../src/shared/FxPlan")
	local HeroAnim = require("../src/shared/HeroAnim")
	local SoundPick = require("../src/shared/SoundPick")
	local Remotes = require("../src/shared/Remotes")
	local AnalyticsSchema = require("../src/shared/AnalyticsSchema")
	local DarkRules = require("../src/shared/DarkRules")
	local MinionRules = require("../src/shared/MinionRules")
	local EnemySim = require("../src/shared/EnemySim")
	local Status = require("../src/shared/Status")
	local CastPlan = require("../src/shared/CastPlan")
	local A = Config.Abilities
	local DS = Config.Destruction
	local MC = Config.Minions

	local function src(path: string): string
		return fs.readFile(path)
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end

	local DARK = {
		"GloomSpike",
		"UmbraWalk",
		"UmbralLegion",
		"InkGrasp",
		"DreadPulse",
		"PitchVeil",
		"NightSiphon",
		"Nightfall",
	}

	test("Dark path: the Mystic's 6th, 8 original moves, numbers 161 to 168", function()
		check(A.sets[21] == "Dark" and A.setName.Dark == "Dark", "the 21st path")
		check(#A.sets >= 21, "21 paths or more (Morph came after, 2026-11-21)")
		check(table.find(Config.Classes.Mystic.paths, "Dark") == 6, "the Mystic's sixth")
		check(AbilityRules.archetypeOf(Config, "Dark") == "Mystic", "Dark is the Mystic's")
		check(AbilityRules.pathReady(Config, "Dark"), "playable")
		check(ProfileSchema.PATHS[21] == "Dark", "saved by name, appended (no migration)")
		check(ProfileSchema.PATH_ARCH.Dark == "Mystic", "its archetype in the save")
		check(CreatorRules.pickOk(Config, "Mystic", "Dark", "hero", "flight"), "a Dark hero can be made")
		check(CreatorRules.pickOk(Config, "Mystic", "Dark", "villain", "speed"), "and a villain")
		check(Remotes.HeroLoadout.schema[2].max == #A.sets, "Hero.Loadout takes path 21")
		check(Remotes.HeroCreate.schema[4].max >= #Config.Classes.Mystic.paths, "Hero.Create takes the 6th")
		check(A.starter.Dark ~= nil and #A.starter.Dark == 2, "starter skills")
		-- six Mystic tabs on the POWERS screen: the narrow phone layout the Elemental's six use
		check(#AbilityRules.paths(Config, "Mystic") == 6, "six Mystic paths")
		check(
			has("src/client/Ui/LoadoutScreen.luau", "#AbilityRules.paths(Config, tabsClass) > 5"),
			"six tabs take the narrow phone layout"
		)
		check(Config.Enemies.EvilTwin.twin.paths.Dark ~= nil, "the evil twin fights as Dark")
		local c = A.setColor.Dark
		local s = A.setColor.Shadow
		check(
			c and math.abs(c[1] - s[1]) + math.abs(c[2] - s[2]) + math.abs(c[3] - s[3]) > 60,
			"its colour is not the Trickster's"
		)
		local slots = { basic = 0, skill = 0, super = 0 }
		for i, id in DARK do
			local row = A.list[id]
			check(row ~= nil and row.set == "Dark" and row.num == 160 + i, id .. " is number " .. 160 + i)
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
				-- original names only: nothing from real shows, films or comics about shadows
				local name = string.lower(row.name)
				for _, bad in
					{ "shadow clone", "sharingan", "arise", "monarch", "venom", "symbiote", "darkseid" }
				do
					check(string.find(name, bad, 1, true) == nil, id .. " is original")
				end
			end
		end
		check(slots.basic == 1 and slots.skill == 6 and slots.super == 1, "a basic, 6 skills, a super")
		check(A.list.UmbraWalk.travel and A.list.UmbraWalk.shape == "dash", "Umbra Walk is the travel power")
	end)

	test(
		"Dark path: the charge-up count stays in range (Ink Grasp charges, Ground Spark gave it up)",
		function()
			local n, mine = 0, 0
			for _, row in A.list do
				if row.charge then
					n += 1
					if row.set == "Dark" then
						mine += 1
					end
				end
			end
			check(n >= 22 and n <= 26, string.format("about 24 (%d)", n))
			check(mine == 1 and A.list.InkGrasp.charge ~= nil, "Dark's one charge-up power")
			check(A.list.GroundSpark.charge == nil, "Ground Spark gave its charge up")
			local volt = 0
			for _, row in A.list do
				if row.set == "Volt" and row.charge then
					volt += 1
				end
			end
			check(volt >= 1, "Storm keeps a charge-up power")
		end
	)

	test("Dark path: shadow soldiers and ink-bone brutes are minions in the one system", function()
		local shade, bone = MC.kinds.shade, MC.kinds.inkbone
		check(shade ~= nil and shade.set == "Dark", "the shadow soldier kind")
		check(bone ~= nil and bone.set == "Dark", "the ink-bone brute kind (cartoon: ink bones, no blood)")
		local ids = {}
		for name, k in MC.kinds do
			check(not ids[k.id], name .. " has its own wire id")
			ids[k.id] = true
			check(k.set ~= nil, name .. " names its path (its look and sounds)")
		end
		check(MinionRules.kindOf(MC, shade.id) == "shade", "shade by wire id")
		check(MinionRules.kindOf(MC, bone.id) == "inkbone", "inkbone by wire id")
		check(bone.slam and bone.slam > 0 and bone.slamStruct > 0, "the brute's slam breaks the ground")
		check(shade.slam == nil, "a soldier cuts one robot")
		local legion = A.list.UmbralLegion
		check(legion.minions == "shade" and legion.minionCount == 3, "Umbral Legion raises three soldiers")
		check(legion.cap.set.minions == "inkbone", "Bone Legion raises ink-bone brutes")
		local more = AbilityRules.effective(Config, "UmbralLegion", 5, 1)
		check(more.minionCount <= MC.perHero, "a fourth rank stays in the per-hero budget")
		local night = A.list.Nightfall
		check(
			night.minions == "shade" and night.minionCount <= MC.perHero,
			"Nightfall's horde fits the budget"
		)
		check(MC.perHero <= 6 and MC.serverCap <= 30, "the budgets did not grow")
		-- a soldier rises, cuts robots near its hero on a cooldown, and the budget holds
		local book = MinionRules.newBook()
		local m = MinionRules.spawn(book, MC, {
			kind = "shade",
			owner = 9,
			x = 0,
			y = 0,
			z = 0,
			now = 0,
			ownerMax = 600,
			dur = 14,
			coeff = legion.minionCoeff,
		})
		check(m.maxHp == math.floor(600 * shade.health + 0.5), "its health from its hero's")
		local owner = { x = 0, y = 0, z = 0 }
		local robot = { id = 1, x = 15, y = 0, z = 0, r = 2 }
		local cuts, t = 0, 0
		while t < 5 do
			t += 0.1
			if MinionRules.step(m, shade, 0.1, t, owner, { robot }) then
				cuts += 1
			end
		end
		check(cuts >= 4, "it cuts (" .. cuts .. ")")
		local n, evict = MinionRules.admit(book, MC, 9, 5)
		check(n == 5 and #evict == 1, "a Nightfall horde replaces the hero's own older soldiers")
		-- robots only: the server's minion hit path never takes players
		local ms = src("src/server/Services/MinionService.luau")
		check(
			string.find(ms, "CombatService.minionHit(", 1, true) ~= nil,
			"they hit through the hero's power"
		)
		check(
			has("src/server/Services/CombatService.luau", "function CombatService.minionHit("),
			"one hit path for every minion"
		)
		local mfx = src("src/client/Fx/MinionFx.luau")
		check(string.find(mfx, "\n\tshade = {", 1, true) ~= nil, "the soldier's body")
		check(string.find(mfx, "\n\tinkbone = {", 1, true) ~= nil, "the brute's body")
		check(string.find(mfx, "PLACEHOLDER ART", 1, true) ~= nil, "placeholder art is labelled")
	end)

	test("Dark path: darkness zones, Umbra Walk's shade reach, the drain and fear (DarkRules)", function()
		local zones = {}
		DarkRules.add(zones, 0, 0, 0, 16, 10, nil, 3)
		DarkRules.add(zones, 100, 0, 0, 16, 10, 7, 3)
		check(DarkRules.inside(zones, 5, 2, 5, 1, nil), "inside the dark")
		check(not DarkRules.inside(zones, 5, 40, 5, 1, nil), "a hero flying high over it is not")
		check(not DarkRules.inside(zones, 100, 0, 0, 1, nil), "another run's dark is not this one's")
		check(DarkRules.inside(zones, 100, 0, 0, 1, 7), "its own run's is")
		check(not DarkRules.inside(zones, 0, 0, 0, 11, nil), "it ends")
		for i = 1, 10 do
			DarkRules.add(zones, i, 0, 0, 5, 20, nil, 3)
		end
		check(#zones == 3, "the list is capped (a spammer never grows it)")
		DarkRules.sweep(zones, 30)
		check(#zones == 0, "swept")
		local W = A.list.UmbraWalk
		check(DarkRules.walkRange(W.range, W.shadeRange, false) == W.range, "the open: its range")
		check(DarkRules.walkRange(W.range, W.shadeRange, true) > W.range, "from shade: further")
		check(W.shadeRange <= 2, "but not absurdly")
		local S = A.list.NightSiphon
		local heal = DarkRules.drainHeal(1000, S.drain, S.pvpDrain, S.drainCap, 100, 1000, false)
		check(heal == 1000 * S.drainCap, "a big hit heals at most the cap (" .. heal .. ")")
		check(DarkRules.drainHeal(100, S.drain, S.pvpDrain, nil, 990, 1000, false) == 10, "never past max")
		check(
			DarkRules.drainHeal(20, S.drain, S.pvpDrain, nil, 0, 1000, true)
				< DarkRules.drainHeal(20, S.drain, S.pvpDrain, nil, 0, 1000, false),
			"less off a player"
		)
		check(DarkRules.drainHeal(0 / 0, S.drain, nil, nil, 0, 1000, false) == 0, "no NaN heals")
		local fx, fz = DarkRules.fleeTo(10, 0, 0, 0, 20)
		check(fx == 30 and fz == 0, "a frightened robot runs away from the dread")
		local gx, gz = DarkRules.fleeTo(0, 0, 0, 0, 20)
		check(gx == gx and gz == gz and math.abs(gx * gx + gz * gz - 400) < 1e-6, "even from on top of it")
	end)

	test("Dark path: a frightened robot runs from the dread and holds its fire", function()
		check(Status.CC.fear, "fear is crowd control (diminishing returns)")
		local sim = EnemySim.new(Config, {
			heightAt = function()
				return 0
			end,
		})
		local e = EnemySim.spawn(sim, "BruteBot", 10, 0, 0, 5)
		check(e ~= nil, "a robot")
		if e then
			local x0 = e.x
			local hero = { id = 1, x = 0, y = 0, z = 0, alive = true }
			EnemySim.applyStatus(sim, e.id, "fear", 2.5, { x = 0, y = 0, z = 0, src = 1 })
			local t = 0
			while t < 1.5 do
				t += 0.05
				EnemySim.step(sim, t, { hero })
			end
			check(e.x > x0 + 3, string.format("it ran away (%.1f -> %.1f)", x0, e.x))
			check(e.state == EnemySim.FLEE and e.windupUntil == 0, "and holds its fire")
		end
	end)

	test("Dark path: fair in PvP (fear slows a player, short holds, a small drain)", function()
		local cs = "src/server/Services/CombatService.luau"
		check(has(cs, 'kind == "slow" or kind == "fear"'), "fear only slows a player")
		for _, id in { "InkGrasp", "DreadPulse", "NightSiphon", "Nightfall" } do
			local row = A.list[id]
			check(row.pvpCC ~= nil and row.pvpCC <= 1, id .. " holds a player at most a second")
		end
		check(A.list.DreadPulse.pvpSlow ~= nil, "the dread's slow on players")
		check(A.list.NightSiphon.pvpDrain < A.list.NightSiphon.drain, "a smaller drain off players")
		local tick = CastPlan.tickEff(A.list.Nightfall, { coeff = 0.3, tick = 0.5 })
		check(tick.pvpCC == A.list.Nightfall.pvpCC, "field ticks carry the PvP hold")
		check(has(cs, "DarkRules.drainHeal("), "the server heals by the rules")
		check(has(cs, "drainFrom(hero, eff"), "on robot and player hits")
	end)

	test("Dark path: Nightfall is crazy damage and destruction when the hand comes down", function()
		local sup = AbilityRules.effective(Config, "Nightfall", 1)
		local total = sup.coeff * (sup.duration / sup.tick) + (sup.endCoeff or 0)
		local best = 0
		for _, id in DARK do
			if A.list[id].slot == "skill" then
				local e = AbilityRules.effective(Config, id, 1)
				best = math.max(best, (e.coeff or 0) + (e.endCoeff or 0))
			end
		end
		check(total > best * 3, string.format("out-damages any skill by far (%.1f vs %.1f)", total, best))
		check(
			BuildingState.abilityStruct(DS, A.list.Nightfall) >= DS.superStruct * (DS.superStructMult or 1),
			"a super's destruction"
		)
		check(A.list.Nightfall.structAtEnd, "the hand breaks the block at the end")
		check(A.list.Nightfall.dark and A.list.PitchVeil.dark, "both are darkness")
		check(A.list.InkGrasp.structDmg >= 500, "Ink Grasp tears up the street")
	end)

	test("Dark path: the server wiring (DarkService, CombatService, StealthService)", function()
		local ds = src("src/server/Services/DarkService.luau")
		check(string.find(ds, "CombatService.darkHook = ", 1, true) ~= nil, "darkness from field casts")
		check(string.find(ds, "CombatService.shadeHook = ", 1, true) ~= nil, "the shade test is the server's")
		check(
			string.find(ds, "StealthService.shadeHook = ", 1, true) ~= nil,
			"sneaking in the dark is in shade"
		)
		check(has("src/server/init.server.luau", '"DarkService"'), "booted")
		check(
			has("src/server/Services/StealthService.luau", "function StealthService.shadedAt("),
			"the sun test"
		)
		check(has("src/server/Services/CombatService.luau", "DarkRules.walkRange("), "Umbra Walk's reach")
		check(AnalyticsSchema.EVENTS.dark_walk ~= nil, "analytics")
		check(Config.Analytics.lowPriority.dark_walk, "sampled")
	end)

	test("Dark path: every move looks, moves, sounds and shows as its own", function()
		local M = Config.FxMoves
		local F = Config.Fx
		local cfx = src("src/client/Fx/CombatFx.luau")
		local afx = src("src/client/Fx/AbilityFx.luau")
		local flairs, hits = {}, {}
		for _, id in DARK do
			local r = M.moves[id]
			check(r ~= nil, id .. " has an effect recipe")
			if r then
				check(not flairs[r.flair] and not hits[r.hit], id .. " flair and hit are its own")
				flairs[r.flair], hits[r.hit] = true, true
			end
		end
		local p = F.paths.Dark
		check(
			p and p.piece == "inkblot" and p.mark == "inkspike" and p.super.look == "nightfall",
			"the path look"
		)
		for _, other in { "Pulse", "Mind", "Spirit", "Light", "Time", "Shadow" } do
			check(
				p.cast ~= F.paths[other].cast
					and p.mark ~= F.paths[other].mark
					and p.head ~= F.paths[other].head,
				"not " .. other .. "'s look"
			)
		end
		check(F.lib.setElement.Dark == "umbral" and F.lib.elements.umbral ~= nil, "its own particles")
		check(F.lib.kinds.gloom ~= nil and F.lib.kinds.voidmote ~= nil, "gloom and void motes")
		check(F.words.Dark and #F.words.Dark == 3, "Comic words")
		for _, name in { "umbra", "legion", "grasp", "dread", "siphon" } do
			check(table.find(FxPlan.CASTS, name) ~= nil, name .. " is a cast")
			check(
				string.find(cfx, "CAST." .. name .. " = function", 1, true) ~= nil,
				"CombatFx draws CAST." .. name
			)
		end
		check(string.find(cfx, "SUPER.nightfall = function", 1, true) ~= nil, "the giant hand")
		check(string.find(cfx, "MARK.inkspike = function", 1, true) ~= nil, "ink spike marks")
		check(string.find(cfx, "HEAD.inkskim = function", 1, true) ~= nil, "ink skim shots")
		check(string.find(cfx, "PIECE.inkblot = function", 1, true) ~= nil, "ink pieces")
		for _, name in
			{
				"TRAIL.inkdrip",
				"TRAIL.tendril",
				"HIT.splatter",
				"HIT.voidcrack",
				"HIT.inkpool",
				"HIT.tendrils",
				"HIT.eyes",
				"HIT.gloomdome",
				"HIT.drain",
				"HIT.handprint",
				"FLAIR.inkrise",
				"FLAIR.gaze",
				"SCREEN.dusk",
			}
		do
			check(string.find(afx, name .. " = function", 1, true) ~= nil, "AbilityFx draws " .. name)
		end
		-- phones: the dusk is one ColorCorrection (no recolouring of the world), and everyone inside the dark sees it
		check(string.find(afx, '"DarkScreen"', 1, true) ~= nil, "a cheap dusk")
		local dfx = src("src/client/Fx/DarkFx.luau")
		check(string.find(dfx, "AbilityFx.dusk(", 1, true) ~= nil, "others inside see the dusk")
		check(string.find(dfx, "FxLib.pieces(", 1, true) ~= nil, "pieces through the effects budget")
		check(string.find(dfx, "PLACEHOLDER ART", 1, true) ~= nil, "placeholder art is labelled")
		check(has("src/client/Controllers/CombatClient.luau", "DarkFx.result(row, r, K)"), "hooked")
		check(has("src/client/Controllers/CombatClient.luau", "hitPause(0.12)"), "the hand's hit-stop")
		-- cast animations
		local seen = {}
		for _, id in DARK do
			local row = A.list[id]
			local clip = HeroAnim.castClip(row, nil, 1)
			check(HeroAnim.CLIPS[clip] ~= nil, id .. " plays " .. clip)
			if row.slot ~= "basic" then
				check(HeroAnim.ABILITY_CLIPS[id] ~= nil, id .. " has its own cast clip")
				check(not seen[clip], id .. " does not share " .. clip)
				seen[clip] = true
			end
		end
		check(HeroAnim.BASIC_CLIPS.Dark and #HeroAnim.BASIC_CLIPS.Dark == 2, "a left and right ink flick")
		check(HeroAnim.PATH_CLIPS.Dark ~= nil, "a fallback for new rows")
		-- icons: a fresh sheet after every uploaded one
		local sheet = 15 -- a later path's sheet may follow (Morph's 16, 2026-11-21)
		for _, id in DARK do
			local ic = Config.Icons.ability[id]
			check(ic ~= nil and ic[1] == sheet, id .. " is on sheet 15")
		end
		check(Config.Icons.sheets[sheet].file == "icons_" .. sheet .. ".png", "the sheet's file")
		check(sheet >= 15, "after the Rogue rework's sheet 14")
		-- sounds (PLACEHOLDER SOUND until its own recordings)
		for _, m in { "cast", "super", "hit", "charge" } do
			check(
				SoundPick.resolve(Config, Config.Audio.paths.Dark[m]) ~= nil,
				"Dark " .. m .. " sound plays"
			)
		end
		-- nothing needs a keyboard: ordinary slots (tap buttons on phones)
		for _, id in DARK do
			local row = A.list[id]
			check(row.slot == "basic" or row.slot == "skill" or row.slot == "super", id .. " sits in a slot")
		end
	end)
end
