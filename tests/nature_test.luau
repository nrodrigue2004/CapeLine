-- The Nature path (Elemental, 2026-11-21; nate: "We should add a power with plants maybe. nature.", and his 03:08Z
-- approvals: summoned plant creatures, and self-healing). Checked here:
--   * 8 original abilities numbered 145 to 152 on the Elemental: a basic, 6 skills with 2 mods and a capstone, a
--     super; every damaging move breaks buildings and ground; the super out-damages any skill by far and wrecks
--   * Heartwood Bloom: an ally regen and bark armour, not a copy of Wild Mend (Wild Mend stays caster-only)
--   * the minions (Config.Minions, Shared.MinionRules): the budget per hero and per server, rising, chasing the
--     nearest robot near the hero, biting on a cooldown, the leash, the timer, health and hero endings, the wire row
--   * the services wiring: MinionService on the summon and decoy hooks, robots only (never players), bark in
--     mitigate, the ally regen, the remote, analytics
--   * every move's own effect recipe, CombatFx look, cast clip, icon cell and (PLACEHOLDER) sound; phones: the
--     draw cap per preset and the effects library
-- Called from tests/run.luau: require("./nature_test")({ test = test, check = check, Config = Config })
-- ONLY="Nature" runs just these.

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
	local MinionRules = require("../src/shared/MinionRules")
	local AnalyticsSchema = require("../src/shared/AnalyticsSchema")
	local A = Config.Abilities
	local DS = Config.Destruction
	local MC = Config.Minions

	local function src(path: string): string
		return fs.readFile(path)
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end

	local NATURE = {
		"ThornVolley",
		"PetalGlide",
		"SproutBrood",
		"BrambleLash",
		"RootEruption",
		"PollenBurst",
		"HeartwoodBloom",
		"ElderwoodRising",
	}

	test("Nature: the Elemental's 6th path, 8 original moves, numbers 145 to 152", function()
		check(A.sets[19] == "Nature" and A.setName.Nature == "Nature", "the 19th path")
		check(table.find(Config.Classes.Elemental.paths, "Nature") == 6, "the Elemental's sixth")
		check(AbilityRules.archetypeOf(Config, "Nature") == "Elemental", "Nature is the Elemental's")
		check(AbilityRules.pathReady(Config, "Nature"), "playable")
		check(ProfileSchema.PATHS[19] == "Nature", "saved by name, appended (no migration)")
		check(ProfileSchema.PATH_ARCH.Nature == "Elemental", "its archetype in the save")
		check(
			CreatorRules.pickOk(Config, "Elemental", "Nature", "hero", "flight"),
			"a Nature hero can be made"
		)
		check(CreatorRules.pickOk(Config, "Elemental", "Nature", "villain", "leap"), "and a villain")
		check(Remotes.HeroLoadout.schema[2].max == #A.sets, "Hero.Loadout takes path 19")
		local most = 0
		for _, arch in Config.Classes.order do
			most = math.max(most, #Config.Classes[arch].paths)
		end
		check(Remotes.HeroCreate.schema[4].max >= most, "Hero.Create takes the Elemental's 6th path")
		check(A.starter.Nature ~= nil and #A.starter.Nature == 2, "starter skills")
		for _, id in A.starter.Nature do
			check(A.list[id] and A.list[id].set == "Nature", id .. " is a Nature starter")
		end
		check(Config.Enemies.EvilTwin.twin.paths.Nature ~= nil, "the evil twin fights as Nature")
		check(A.setColor.Nature ~= nil, "a path colour")
		local slots = { basic = 0, skill = 0, super = 0 }
		for i, id in NATURE do
			local row = A.list[id]
			check(row ~= nil and row.set == "Nature" and row.num == 144 + i, id .. " is number " .. 144 + i)
			if row then
				slots[row.slot] += 1
				check(row.name ~= nil and #row.name > 2, id .. " has a name")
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
				-- original names only, and nothing from Earth's stone kit
				local name = string.lower(row.name)
				for _, bad in { "groot", "poison ivy", "swamp thing", "treebeard", "ent ", "vine snare" } do
					check(string.find(name, bad, 1, true) == nil, id .. " is original")
				end
			end
		end
		check(slots.basic == 1 and slots.skill == 6 and slots.super == 1, "a basic, 6 skills, a super")
		check(
			A.list.PetalGlide.travel and A.list.PetalGlide.shape == "ride",
			"Petal Glide is the travel power"
		)
		check(A.list.BrambleLash.shape == "chain" and A.list.BrambleLash.targets >= 3, "the briar jumps")
		check(A.list.RootEruption.structDmg >= 1000, "the roots tear up the street")
		check(A.list.PollenBurst.status == "blind", "pollen blinds")
	end)

	test("Nature: Heartwood Bloom heals the party with bark armour (not a Wild Mend copy)", function()
		local hb = A.list.HeartwoodBloom
		check(hb.buff == "regen" and hb.allies == true and hb.radius >= 15, "an ally regen round the caster")
		check(not A.list.WildMend.allies, "Wild Mend stays the caster's own")
		local bark = 0
		for _, x in hb.extra or {} do
			if x[1] == "bark" then
				bark = x[2]
			end
		end
		check(bark > 0 and bark <= 0.3, "bark armour (" .. bark .. ")")
		local cap = AbilityRules.effective(Config, "HeartwoodBloom", 5, 1)
		local capBark = 0
		for _, x in cap.extra or {} do
			if x[1] == "bark" then
				capBark = x[2]
			end
		end
		check(capBark > bark, "Ironbark thickens it")
		local total = hb.value * hb.duration
		check(total >= 0.15 and total <= 0.3, "heals about a fifth over its seconds (" .. total .. ")")
		local hs, cs = "src/server/Services/HeroService.luau", "src/server/Services/CombatService.luau"
		check(has(hs, "bark = 32768"), "others see the bark")
		check(has(hs, 'Status.value(hero.status, "bark", now, 0)'), "bark cuts damage taken")
		check(has(hs, "math.min(0.6,"), "never more than 60%")
		check(has(cs, "for _, h in targets do"), "every ally reached heals")
		check(
			has(cs, "HeroService.Supported:Fire(hero, healed)"),
			"healing allies counts as support (polish pass 20: only health really restored)"
		)
		check(
			has("src/client/Fx/AuraFx.luau", "bark = 32768")
				and has("src/client/Fx/AuraFx.luau", 'FxLib.emit("petal"'),
			"the bark look is its own (petals through the effects budget)"
		)
	end)

	test("Nature: the super is crazy damage and destruction, and raises an Elder Treant", function()
		local sup = AbilityRules.effective(Config, "ElderwoodRising", 1)
		local ticks = sup.duration / sup.tick
		local total = sup.coeff * ticks + (sup.endCoeff or 0)
		local best = 0
		for _, id in NATURE do
			if A.list[id].slot == "skill" then
				local e = AbilityRules.effective(Config, id, 1)
				best = math.max(best, (e.coeff or 0) * (e.channel or 1) + (e.endCoeff or 0))
			end
		end
		check(total > best * 3, string.format("out-damages any skill by far (%.1f vs %.1f)", total, best))
		check(
			BuildingState.abilityStruct(DS, A.list.ElderwoodRising)
				>= DS.superStruct * (DS.superStructMult or 1),
			"a super's destruction"
		)
		check(A.list.ElderwoodRising.tickStruct >= 1500, "every tick wrecks")
		check(A.list.ElderwoodRising.minions == "elder", "the Elder Treant steps out")
		check(MC.kinds.elder.slam > 0 and MC.kinds.elder.slamStruct > 0, "its slam breaks the ground")
	end)

	test("Nature: minions stay inside the budget (per hero, per server)", function()
		check(MC.perHero <= 6 and MC.serverCap <= 30, "small budgets")
		check(
			MC.draw.low <= 8 and MC.draw.low < MC.draw.medium and MC.draw.medium <= MC.draw.high,
			"draw caps"
		)
		local book = MinionRules.newBook()
		local function raise(owner: number, kind: string, want: number)
			local n, evict = MinionRules.admit(book, MC, owner, want)
			for _, m in evict do
				m.ended = "budget"
			end
			for i = 1, n do
				MinionRules.spawn(book, MC, {
					kind = kind,
					owner = owner,
					x = i,
					y = 0,
					z = 0,
					now = 0,
					ownerMax = 1000,
					dur = 10,
					coeff = 0.4,
				})
			end
			return n, #evict
		end
		local n, ev = raise(1, "sprout", 3)
		check(n == 3 and ev == 0, "three sprouts")
		n, ev = raise(1, "sprout", 3)
		check(n == 3 and ev == 1, "a second brood replaces the oldest past 5")
		check(MinionRules.countOf(book, 1) == MC.perHero, "never more than perHero")
		MinionRules.sweep(book)
		-- fill the server with other heroes
		local owner = 100
		while #book.list < MC.serverCap do
			raise(owner, "sprout", math.min(3, MC.serverCap - #book.list))
			owner += 1
		end
		local function othersLive(): number
			local c = 0
			for _, m in book.list do
				if m.owner ~= 1 and not m.ended then
					c += 1
				end
			end
			return c
		end
		local others = othersLive()
		n, ev = raise(999, "sprout", 3)
		check(n == 0 and ev == 0, "a full server refuses a hero with none of its own")
		n, ev = raise(1, "elder", 1)
		check(n == 1 and ev == 1, "a hero with its own makes room from them")
		check(othersLive() == others, "never another hero's")
		local live = 0
		for _, m in book.list do
			if not m.ended then
				live += 1
			end
		end
		check(live <= MC.serverCap, "the server cap holds")
		local hp = book.list[#book.list]
		check(hp.kind == "elder" and hp.maxHp == math.floor(1000 * MC.kinds.elder.health + 0.5), "its health")
	end)

	test(
		"Nature: a minion rises, chases the nearest robot near its hero, bites on a cooldown and ends",
		function()
			local k = MC.kinds.sprout
			local book = MinionRules.newBook()
			local m = MinionRules.spawn(book, MC, {
				kind = "sprout",
				owner = 7,
				x = 0,
				y = 0,
				z = 0,
				now = 0,
				ownerMax = 500,
				dur = 10,
				coeff = 0.45,
			})
			local owner = { x = 0, y = 0, z = 0 }
			local near = { id = 1, x = 20, y = 0, z = 0, r = 2 }
			local far = { id = 2, x = k.leash + 20, y = 0, z = 0, r = 2 }
			check(MinionRules.step(m, k, 0.1, 0.1, owner, { near }) == nil, "rising: no bite yet")
			check(m.state == MinionRules.STATE.rise and m.x == 0, "and it stays put")
			local bites, t = 0, k.rise
			local hitAt = {}
			while t < 5 do
				t += 0.1
				local hit = MinionRules.step(m, k, 0.1, t, owner, { near, far })
				if hit then
					check(hit.id == 1, "it bites the robot near its hero, never the far one")
					bites += 1
					table.insert(hitAt, t)
				end
			end
			check(bites >= 3, "bites (" .. bites .. ")")
			for i = 2, #hitAt do
				check(hitAt[i] - hitAt[i - 1] >= k.every - 1e-6, "on its cooldown")
			end
			check(math.abs(m.x - near.x) <= k.reach + 1 + 0.5, "it walked to the robot")
			check(m.atk == bites, "devices see each bite")
			-- with nothing to fight it trots after its hero
			local h2 = { x = 40, y = 0, z = 0 }
			for _ = 1, 30 do
				t += 0.1
				MinionRules.step(m, k, 0.1, t, h2, {})
			end
			check(math.abs(m.x - h2.x) <= k.follow + 0.01, "follows its hero")
			-- the leash
			MinionRules.step(m, k, 0.1, t + 0.1, { x = 1000, y = 0, z = 0 }, {})
			check(m.ended == "leash", "left far behind: gone")
			-- the timer
			local m2 = MinionRules.spawn(
				book,
				MC,
				{ kind = "sprout", owner = 7, x = 0, y = 0, z = 0, now = 0, dur = 3 }
			)
			MinionRules.step(m2, k, 0.1, 3.1, owner, {})
			check(m2.ended == "time", "its time runs out")
			-- health
			local m3 =
				MinionRules.spawn(book, MC, { kind = "sprout", owner = 7, x = 0, y = 0, z = 0, now = 0 })
			check(not MinionRules.hurt(m3, m3.maxHp * 0.5) and not m3.ended, "a robot's hit wears it down")
			check(MinionRules.hurt(m3, m3.maxHp) and m3.ended == "health", "and ends it")
			-- the hero gone
			local m4 =
				MinionRules.spawn(book, MC, { kind = "sprout", owner = 7, x = 0, y = 0, z = 0, now = 0 })
			MinionRules.step(m4, k, 0.1, 1, nil, {})
			check(m4.ended == "owner", "its hero gone, Downed or travelling: gone")
			local gone = MinionRules.sweep(book)
			check(#gone == 4 and #book.list == 0, "swept")
			-- the wire row
			local row = MinionRules.pack(m)
			check(#row == 11 and row[2] == k.id and row[11] == MinionRules.ENDS.leash, "one short row")
			check(row[6] >= 0 and row[6] <= 255 and row[7] >= 0 and row[7] <= 255, "bytes for yaw and health")
			local name = MinionRules.kindOf(MC, 2)
			check(name == "elder", "kinds by wire id")
		end
	)

	test("Nature: the server runs the minions and never lets them hit players", function()
		local ms, cs = "src/server/Services/MinionService.luau", "src/server/Services/CombatService.luau"
		check(has("src/server/init.server.luau", 'boot("MinionService", MinionService.init)'), "booted")
		check(has(ms, "CombatService.summonHook = MinionService.summon"), "casts raise them")
		check(has(ms, "EnemyService.decoyHitHook = onDecoyHit"), "robots wear them down")
		check(has(ms, "HeroService.addDecoy(") and has(ms, "HeroService.dropDecoy("), "robots aim at them")
		check(has(ms, "CombatService.minionHit("), "their hits are the hero's")
		check(
			has(cs, "if not c.hero and not c.copy and c.id < PVP_BASE then"),
			"robots only, never players or copies"
		)
		check(has(cs, "CombatService.summonHook(hero, eff, num, at)"), "a cast with minions summons")
		check(has("src/server/Services/EnemyService.luau", "EnemyService.decoyHitHook(ev.hero"), "decoy hits")
		check(has(ms, 'Net.fire("MinionState"'), "devices get their rows")
		check(Remotes.MinionState ~= nil and Remotes.MinionState.dir == "S2C", "the MinionState remote")
		check(AnalyticsSchema.EVENTS.minion_done ~= nil, "analytics: how minions end")
		check(has(ms, "Config.Analytics.castSample"), "sampled like casts")
		-- phones: the device draws few, part-built, through the effects library
		local fx = "src/client/Fx/MinionFx.luau"
		check(has(fx, "PLACEHOLDER ART"), "placeholder bodies are labelled")
		check(has(fx, "MC.draw[") or has(fx, "M.draw["), "a draw cap per preset")
		check(has(fx, "BulkMoveTo"), "moved in bulk")
		check(has(fx, "FxLib."), "particles through the effects budget")
		check(has("src/client/init.client.luau", "MinionFx"), "started on devices")
	end)

	test("Nature: every move looks, moves, sounds and shows as its own", function()
		local M = Config.FxMoves
		local F = Config.Fx
		local cfx = src("src/client/Fx/CombatFx.luau")
		local afx = src("src/client/Fx/AbilityFx.luau")
		local flairs, hits = {}, {}
		for _, id in NATURE do
			local r = M.moves[id]
			check(r ~= nil, id .. " has an effect recipe")
			if r then
				check(not flairs[r.flair] and not hits[r.hit], id .. " flair and hit are its own")
				flairs[r.flair], hits[r.hit] = true, true
			end
		end
		local p = F.paths.Nature
		check(
			p and p.piece == "thorn" and p.mark == "thornburst" and p.super.look == "elderwood",
			"the path look"
		)
		check(p.cast ~= F.paths.Earth.cast and p.mark ~= F.paths.Earth.mark, "not Earth's")
		check(F.lib.setElement.Nature == "verdant" and F.lib.elements.verdant ~= nil, "its own particles")
		check(F.lib.setElement.Nature ~= F.lib.setElement.Earth, "not Earth's particles")
		check(F.words.Nature and #F.words.Nature == 3, "Comic words")
		for _, name in { "bloom", "sprout", "pollen", "bark" } do
			check(table.find(FxPlan.CASTS, name) ~= nil, name .. " is a cast")
			check(
				string.find(cfx, "CAST." .. name .. " = function", 1, true) ~= nil,
				"CombatFx draws CAST." .. name
			)
		end
		check(string.find(cfx, "SUPER.elderwood = function", 1, true) ~= nil, "the Elderwood tree")
		check(string.find(cfx, "MARK.thornburst = function", 1, true) ~= nil, "thorn marks")
		check(string.find(cfx, "HEAD.thorn = function", 1, true) ~= nil, "thorn heads")
		check(string.find(cfx, "PIECE.thorn = function", 1, true) ~= nil, "thorn pieces")
		check(string.find(cfx, 'if set == "Nature" then', 1, true) ~= nil, "the briar's own chain")
		for _, name in { "TRAIL.vine", "HIT.thorns", "HIT.roots", "HIT.spores", "FLAIR.blossom" } do
			check(string.find(afx, name .. " = function", 1, true) ~= nil, "AbilityFx draws " .. name)
		end
		-- cast animations
		local seen = {}
		for _, id in NATURE do
			local row = A.list[id]
			local clip = HeroAnim.castClip(row, nil, 1)
			check(HeroAnim.CLIPS[clip] ~= nil, id .. " plays " .. clip)
			if row.slot ~= "basic" then
				check(HeroAnim.ABILITY_CLIPS[id] ~= nil, id .. " has its own cast clip")
				check(not seen[clip], id .. " does not share " .. clip)
				seen[clip] = true
			end
		end
		local basic = HeroAnim.BASIC_CLIPS.Nature
		check(basic and #basic == 2, "a left and right thorn flick")
		-- icons (sheet 10, uploaded; the Time path's sheet 11 came after it, 2026-11-21)
		for _, id in NATURE do
			local ic = Config.Icons.ability[id]
			check(ic ~= nil and Config.Icons.sheets[ic[1]] ~= nil, id .. " has an icon cell")
			check(ic ~= nil and ic[1] == 10, id .. " is on the Nature sheet")
		end
		-- sounds (PLACEHOLDER SOUND until its own recordings)
		for _, m in { "cast", "super", "hit", "charge" } do
			check(
				SoundPick.resolve(Config, Config.Audio.paths.Nature[m]) ~= nil,
				"Nature " .. m .. " sound plays"
			)
		end
		check(has("src/config/Audio.luau", "PLACEHOLDER SOUND"), "marked placeholder")
		-- nothing needs a keyboard: ordinary slots (tap buttons on phones)
		for _, id in NATURE do
			local row = A.list[id]
			check(row.slot == "basic" or row.slot == "skill" or row.slot == "super", id .. " sits in a slot")
		end
	end)
end
