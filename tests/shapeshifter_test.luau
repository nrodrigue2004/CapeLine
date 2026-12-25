-- The Shapeshifter class, step 1 (nate 2026-11-21: "Own 5th class", "kinda like ant man + beast boy"; paths: Size
-- first, then Nature, then Time). Checked here:
--   * the 5th archetype: its base numbers between the Rogue and the Powerhouse, its Adapt passive, every path in
--     exactly one archetype, 27 paths and 216 powers (Nature, Time, Dark, Sound, Morph, Reality, Magnetism, Mimic and Energy since 2026-11-21), the creator's and the network's numbers
--   * the Size path (id Colossus, moved from Powerhouse): Shrink as a real 25 s form (tiny, fast, hard to hit, its
--     hits crit), Grow longer and stronger, Titan Form wrecks more
--   * the Beast path (Powerhouse, in Colossus's place): 8 original abilities, Wild Mend's self-healing, a super of
--     crazy damage and destruction, every damaging move breaking buildings
--   * every new or reworked move has its own effect recipe, cast animation, icon and sound, drawn by the client
--   * save v17: Colossus heroes become Shapeshifters; borrows the new class line no longer allows are refunded
--   * ShiftRules (the passive, the tiny form, the regen ticks) and the services that use it; phones: the tiny
--     form's twinkles go through the effects budget, nothing new needs a keyboard
-- Called from tests/run.luau: require("./shapeshifter_test")({ test = test, check = check, Config = Config })
-- ONLY="Shapeshifter" runs just these.

local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local AbilityRules = require("../src/shared/AbilityRules")
	local ProfileSchema = require("../src/shared/ProfileSchema")
	local ShiftRules = require("../src/shared/ShiftRules")
	local CreatorRules = require("../src/shared/CreatorRules")
	local BuildingState = require("../src/shared/BuildingState")
	local FxPlan = require("../src/shared/FxPlan")
	local HeroAnim = require("../src/shared/HeroAnim")
	local SoundPick = require("../src/shared/SoundPick")
	local Remotes = require("../src/shared/Remotes")
	local A = Config.Abilities
	local CL = Config.Classes
	local DS = Config.Destruction

	local function src(path: string): string
		return fs.readFile(path)
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end
	local function rowsOf(set: string): { any }
		local out = {}
		for _, id in A.order do
			if A.list[id].set == set then
				table.insert(out, A.list[id])
			end
		end
		return out
	end

	local SIZE = {
		"GiantSwipe",
		"GiantStride",
		"Grow",
		"CarToss",
		"ThunderClap",
		"BoulderFist",
		"ShrinkDodge",
		"TitanForm",
	}
	local BEAST = {
		"FeralClaws",
		"Pounce",
		"PrimalRoar",
		"Maul",
		"WildMend",
		"WildBound",
		"SavageFrenzy",
		"ApexRampage",
	}

	test("Shapeshifter: a 5th archetype with its own numbers and passive; 28 paths, 226 powers", function()
		check(
			#CL.order == 5 and CL.order[5] == "Shapeshifter",
			"the Shapeshifter is fifth (old numbers keep theirs)"
		)
		check(CL.order[1] == "Elemental" and CL.order[4] == "Mystic", "the first four stay put")
		local S, R, P = CL.Shapeshifter, CL.Rogue, CL.Powerhouse
		check(
			S.healthMult > R.healthMult and S.healthMult < P.healthMult,
			"health between the Rogue and the Powerhouse"
		)
		check(S.damageMult < R.damageMult and S.damageMult > P.damageMult, "damage between them")
		check(S.passive.id == "Adapt" and S.passive.duration > 0, "the Adapt passive")
		check(
			S.passive.bonus > 0 and S.passive.bonus <= 0.2 and S.passive.mitigation <= 0.2,
			"a modest Adapt"
		)
		check(
			S.paths[1] == "Colossus" and S.paths[2] == "Morph" and S.paths[3] == "Mimic" and #S.paths == 3,
			"Size first, then Morph, then Mimic (2026-11-21; Nature went to the Elemental)"
		)
		check(
			table.find(P.paths, "Beast") ~= nil and table.find(P.paths, "Colossus") == nil,
			"Powerhouse has Beast"
		)
		local owner = {}
		local n = 0
		for _, arch in CL.order do
			for _, path in CL[arch].paths do
				check(owner[path] == nil, path .. " is in one archetype")
				owner[path] = arch
				n += 1
			end
		end
		check(n == 28 and #A.sets == 28, "28 paths")
		for _, set in A.sets do
			check(owner[set] ~= nil, set .. " has an archetype")
			check(AbilityRules.pathReady(Config, set), set .. " is playable")
			local want = if set == "Fire" or set == "Frost" then 9 else 8 -- the held beam and breath (2026-11-23)
			check(#rowsOf(set) == want, set .. " has " .. want .. " abilities")
		end
		check(#A.order == 226, "226 powers")
		check(A.setName.Colossus == "Size" and A.setName.Beast == "Beast", "shown as Size and Beast")
		check(AbilityRules.archetypeOf(Config, "Colossus") == "Shapeshifter", "Size is the Shapeshifter's")
		check(AbilityRules.archetypeOf(Config, "Beast") == "Powerhouse", "Beast is the Powerhouse's")
		-- ProfileSchema's lists agree with the config
		check(
			#ProfileSchema.ARCHETYPES == 5 and ProfileSchema.ARCHETYPES[5] == "Shapeshifter",
			"save archetypes"
		)
		check(#ProfileSchema.PATHS == 28, "save paths")
		for i, set in A.sets do
			check(ProfileSchema.PATHS[i] == set, "save path " .. i .. " is " .. set)
			check(ProfileSchema.PATH_ARCH[set] == owner[set], set .. "'s archetype in the save")
		end
		-- the creator and the network take the 5th archetype and the 18th path
		check(
			CreatorRules.pickOk(Config, "Shapeshifter", "Colossus", "hero", "flight"),
			"a Size hero can be made"
		)
		check(CreatorRules.pickOk(Config, "Powerhouse", "Beast", "villain", "leap"), "a Beast villain too")
		check(not CreatorRules.pickOk(Config, "Powerhouse", "Colossus", "hero"), "Size is no Powerhouse path")
		local create = Remotes.HeroCreate.schema[3]
		check(create.max == #CL.order, "Hero.Create takes archetype 1-5")
		check(Remotes.HeroLoadout.schema[2].max == #A.sets, "Hero.Loadout takes every path (1-23)")
		check(A.starter.Beast ~= nil and #A.starter.Beast == 2, "Beast's starter skills")
		-- the evil twin knows Beast's fighting style
		check(Config.Enemies.EvilTwin.twin.paths.Beast ~= nil, "the evil twin fights as a Beast")
	end)

	test("Shapeshifter: Size is a real size-shifting path (Shrink 25 s, Grow longer and harder)", function()
		for i, id in SIZE do
			local row = A.list[id]
			check(
				row ~= nil and row.set == "Colossus" and row.num == 104 + i,
				id .. " kept its id and number"
			)
		end
		local sh = A.list.ShrinkDodge
		check(sh.name == "Shrink", "Shrink Dodge is Shrink")
		check(sh.form == "tiny" and sh.formDur >= 25 and sh.scale <= 0.4, "tiny for 25 s")
		check(sh.cd > sh.formDur, "its cooldown outlasts it")
		local evade, speed = 0, 0
		for _, x in sh.extra do
			if x[1] == "evade" then
				evade = x[2]
			elseif x[1] == "speed" then
				speed = x[2]
			end
		end
		check(evade >= 0.3 and evade <= 0.5, "hard to hit, never untouchable (" .. evade .. ")")
		check(speed > 0, "fast")
		check(sh.tinyCrit == true and (sh.tinyBonus or 0) > 0, "its tiny hits crit, a little harder")
		local cap = AbilityRules.effective(Config, "ShrinkDodge", 5, 1)
		check(cap.tinyBonus > sh.tinyBonus and cap.critHits == nil, "the capstone sharpens the tiny crits")
		check(cap.formDur > sh.formDur, "Long Shrink still lasts longer")
		local g = A.list.Grow
		check(g.duration >= 15 and g.scale >= 2.4, "Grow lasts 15 s and is bigger")
		local power = 0
		for _, x in g.extra do
			if x[1] == "power" then
				power = x[2]
			end
		end
		check(power >= 0.45 and g.value >= 0.3 and (g.giantStruct or 1) > 1, "Grow hits and breaks harder")
		check(Config.Fx.giant.forms.giant == g.scale, "the giant look's scale follows Grow")
		check(A.list.TitanForm.tickStruct >= 1200, "Titan Form wrecks the block")
		check(A.starter.Colossus[1] == "GiantStride", "Size starters kept")
	end)

	test("Shapeshifter: Beast has 8 original moves, self-healing and a crazy super", function()
		local slots = { basic = 0, skill = 0, super = 0 }
		for i, id in BEAST do
			local row = A.list[id]
			check(
				row ~= nil and row.set == "Beast" and row.num == 136 + i,
				id .. " is Beast's number " .. 136 + i
			)
			if row then
				slots[row.slot] += 1
				check(row.name ~= nil and #row.name > 2, id .. " has a name")
				if row.slot ~= "basic" then
					check(row.mods and #row.mods == 2 and row.cap ~= nil, id .. " has 2 mods and a capstone")
				end
				-- every damaging move breaks buildings and ground (Destruction pillar)
				if (row.coeff or 0) > 0 then
					check(BuildingState.abilityStruct(DS, row) > 0, id .. " breaks buildings")
				end
			end
		end
		check(slots.basic == 1 and slots.skill == 6 and slots.super == 1, "a basic, 6 skills, a super")
		check(#A.list.FeralClaws.hits >= 3, "the claws are a combo")
		check(A.list.Pounce.shape == "leap" and A.list.Pounce.status == "stun", "Pounce pins")
		check(
			A.list.PrimalRoar.shape == "cone" and A.list.PrimalRoar.structDmg > 0,
			"the roar blows the walls in"
		)
		local maul = A.list.Maul
		check(maul.channel and maul.endCoeff > 1 and maul.endStatus == "knockback", "Maul rakes, then hurls")
		local mend = A.list.WildMend
		check(mend.buff == "regen" and not mend.allies, "Wild Mend heals the caster only")
		local total = ShiftRules.regenTotal(mend)
		check(total >= 0.25 and total <= 0.35, "Wild Mend heals about 30% over its seconds (" .. total .. ")")
		check(#ShiftRules.regenTicks(mend) == mend.duration, "a tick each second")
		for _, t in ShiftRules.regenTicks(mend) do
			check(t > 0 and t < mend.duration, "every tick lands inside the buff")
		end
		check(A.list.WildBound.travel and A.list.WildBound.shape == "launch", "Wild Bound is a travel leap")
		check(A.list.SavageFrenzy.buff == "attackSpeed", "a frenzy")
		-- the super: crazy damage and destruction (superMult, superStructMult)
		local sup = AbilityRules.effective(Config, "ApexRampage", 1)
		local ticks = sup.duration / sup.tick
		local total2 = sup.coeff * ticks + (sup.endCoeff or 0)
		local best = 0
		for _, id in BEAST do
			local row = A.list[id]
			if row.slot == "skill" then
				local e = AbilityRules.effective(Config, id, 1)
				best = math.max(best, (e.coeff or 0) * (e.channel or 1) + (e.endCoeff or 0))
			end
		end
		check(
			total2 > best * 3,
			string.format("the super out-damages any skill by far (%.1f vs %.1f)", total2, best)
		)
		check(
			BuildingState.abilityStruct(DS, A.list.ApexRampage) >= DS.superStruct * (DS.superStructMult or 1),
			"the super is worth a super's destruction"
		)
		check(A.list.ApexRampage.tickStruct >= 1500, "and every tick wrecks")
		check(
			A.list.ApexRampage.form == "feral" and Config.Fx.giant.forms.feral == A.list.ApexRampage.scale,
			"feral form"
		)
		-- original names only (nothing named after a real hero)
		for _, id in BEAST do
			local name = string.lower(A.list[id].name)
			for _, bad in { "hulk", "wolverine", "beast boy", "ant", "pym", "logan" } do
				check(
					string.find(name, bad, 1, true) == nil or bad == "ant" and name ~= "ant",
					id .. " is original"
				)
			end
		end
	end)

	test("Shapeshifter: every new or reworked move looks, moves, sounds and shows as its own", function()
		local M = Config.FxMoves
		local F = Config.Fx
		local cfx = src("src/client/Fx/CombatFx.luau")
		local list = table.clone(BEAST)
		table.insert(list, "Grow")
		table.insert(list, "ShrinkDodge")
		table.insert(list, "TitanForm")
		local flairs, hits = {}, {}
		for _, id in BEAST do
			local r = M.moves[id]
			check(r ~= nil, id .. " has an effect recipe")
			if r then
				check(not flairs[r.flair] and not hits[r.hit], id .. " flair and hit are its own in Beast")
				flairs[r.flair], hits[r.hit] = true, true
			end
		end
		check(
			M.moves.Grow.cast == "growth" and M.moves.ShrinkDodge.cast == "shrink",
			"Grow and Shrink cast their own"
		)
		for _, name in { "snarl", "shrink", "growth" } do
			check(table.find(FxPlan.CASTS, name) ~= nil, name .. " is a cast")
			check(
				string.find(cfx, "CAST." .. name .. " = function", 1, true) ~= nil,
				"CombatFx draws CAST." .. name
			)
		end
		check(string.find(cfx, "MARK.claw = function", 1, true) ~= nil, "CombatFx draws the claw marks")
		check(string.find(cfx, "SUPER.rampage = function", 1, true) ~= nil, "CombatFx draws the Apex Rampage")
		local p = F.paths.Beast
		check(p and p.mark == "claw" and p.cast == "snarl" and p.super.look == "rampage", "Beast's path look")
		check(F.lib.setElement.Beast == "feral" and F.lib.elements.feral ~= nil, "Beast's own particles")
		check(F.words.Beast and #F.words.Beast == 3, "Beast's Comic words")
		-- cast animations: each its own clip, whole-body
		local seen = {}
		for _, id in list do
			local row = A.list[id]
			local clip = HeroAnim.castClip(row, nil, 1)
			check(HeroAnim.CLIPS[clip] ~= nil, id .. " plays " .. clip)
			if row.slot ~= "basic" then
				check(HeroAnim.ABILITY_CLIPS[id] ~= nil, id .. " has its own cast clip")
				check(not seen[clip], id .. " does not share " .. clip)
				seen[clip] = true
			end
		end
		check(
			HeroAnim.ABILITY_CLIPS.Grow == "growSurge" and HeroAnim.ABILITY_CLIPS.ShrinkDodge == "shrinkTuck",
			"new clips"
		)
		local basic = HeroAnim.BASIC_CLIPS.Beast
		check(basic and #basic == #A.list.FeralClaws.hits, "a clawing swing for every hit of the combo")
		for _, c in basic do
			local clip = HeroAnim.CLIPS[c]
			check(
				clip ~= nil and (clip.joints.RightHip ~= nil or clip.joints.LeftHip ~= nil),
				c .. " is whole-body"
			)
		end
		-- icons: every power has one (the Beast sheet is new; its upload is a follow-up)
		for _, id in BEAST do
			local ic = Config.Icons.ability[id]
			check(ic ~= nil and Config.Icons.sheets[ic[1]] ~= nil, id .. " has an icon cell")
		end
		check(Config.Icons.ability.ShrinkDodge ~= nil and Config.Icons.ability.Grow ~= nil, "Size icons kept")
		-- sounds: Beast's layer resolves (PLACEHOLDER SOUND until its own recordings)
		for _, m in { "cast", "super", "hit", "charge" } do
			check(
				SoundPick.resolve(Config, Config.Audio.paths.Beast[m]) ~= nil,
				"Beast " .. m .. " sound plays"
			)
		end
	end)

	test("Shapeshifter: Adapt, the tiny form and Wild Mend run on the server through ShiftRules", function()
		local pass = CL.Shapeshifter.passive
		local d, t = ShiftRules.adapt(pass, 10, 12)
		check(d == 1 + pass.bonus and t == 1 - pass.mitigation, "inside the window")
		d, t = ShiftRules.adapt(pass, 13, 12)
		check(d == 1 and t == 1, "after it")
		d, t = ShiftRules.adapt(CL.Powerhouse.passive, 10, 12)
		check(d == 1 and t == 1, "only the Shapeshifter adapts")
		check(ShiftRules.adaptUntil(pass, 5) == 5 + pass.duration, "a change of form opens the window")
		check(ShiftRules.adaptUntil(CL.Rogue.passive, 5) == nil, "not for others")
		local crit, mult = ShiftRules.tinyHit(0.1, true)
		check(crit and math.abs(mult - 1.1) < 1e-9, "a tiny hit crits, a little harder")
		crit, mult = ShiftRules.tinyHit(0.1, false)
		check(not crit and mult == 1, "back to normal size: no crit")
		crit = ShiftRules.tinyHit(nil, true)
		check(not crit, "a tiny form without Shrink (another source) does not crit")
		check(
			ShiftRules.evades(0.4, 0.2, true) and not ShiftRules.evades(0.4, 0.6, true),
			"40% of attacks miss"
		)
		check(not ShiftRules.evades(0.4, 0.1, false), "falls and story damage still land")
		local hs, cs = "src/server/Services/HeroService.luau", "src/server/Services/CombatService.luau"
		check(has(hs, "ShiftRules.adapt(class.passive, now, hero.adaptUntil)"), "damage taken adapts")
		check(
			has(hs, "ShiftRules.evades(")
				and has(hs, 'local evade = Status.value(hero.status, "evade", now, 0)'),
			"the tiny form evades"
		)
		check(
			has(hs, "HeroService.adapt(hero) -- back to normal is a change of form too"),
			"leaving a form adapts"
		)
		check(
			has(cs, 'ShiftRules.tinyHit(hero.tinyCrit, HeroService.inForm(hero, "tiny"))'),
			"tiny hits crit"
		)
		check(has(cs, "ShiftRules.adapt(passive, os.clock(), hero.adaptUntil)"), "damage dealt adapts")
		check(has(cs, "for _, at in ShiftRules.regenTicks(eff) do"), "Wild Mend ticks")
		check(has(cs, "hero.formStruct and os.clock() < (hero.formUntil or 0)"), "a giant breaks more")
		check(has(hs, "evade = 8192") and has(hs, "regen = 16384"), "others see the tiny and healing buffs")
		-- phones: the tiny form's look and the healing glow go through the effects library's budget
		check(
			has("src/client/Fx/FormFx.luau", 'FxLib.emit("spark", color, root.Position, G.tiny.count)'),
			"sparks (tone pass, 2026-12-25: were twinkles)"
		)
		check(has("src/client/Fx/AuraFx.luau", 'FxLib.emit("wisp", MEND'), "Wild Mend's glow")
		check(Config.Fx.giant.tiny.count <= 3 and Config.Fx.giant.tiny.every >= 0.15, "light on phones")
		-- nothing new needs a keyboard: the new moves are ordinary skill and super slots (tap buttons on phones)
		for _, id in BEAST do
			local row = A.list[id]
			check(row.slot == "basic" or row.slot == "skill" or row.slot == "super", id .. " sits in a slot")
		end
	end)

	test(
		"Shapeshifter: save v17 turns Colossus heroes into Shapeshifters and refunds what no longer fits",
		function()
			check(ProfileSchema.VERSION >= 17 and ProfileSchema.MIGRATIONS[17] ~= nil, "save v17")
			local function hero(
				startSet: string,
				level: number,
				ranks: { [string]: number },
				skills: { string }
			)
				local c = ProfileSchema.newCharacter("hero", "Powerhouse")
				c.startSet = startSet
				c.level = level
				c.ranks = ranks
				c.mods = {}
				for id in ranks do
					c.mods[id] = 1
				end
				c.loadouts = {
					{ set = startSet, basic = AbilityRules.basicOf(Config, startSet), skills = skills },
					{
						set = startSet,
						basic = AbilityRules.basicOf(Config, startSet),
						skills = table.clone(skills),
					},
				}
				c.respecAt = 2 ^ 31
				return c
			end
			local p = ProfileSchema.default()
			p.version = 16
			p.currency.credits = 1000
			-- a level 20 Colossus hero who borrowed two Titan skills (same class before v17, cross-class now, under 25)
			local low = hero(
				"Colossus",
				20,
				{ GiantSwipe = 1, GiantStride = 2, BoulderFist = 1, GroundSlam = 2, Brace = 1 },
				{ "GiantStride", "GroundSlam", "Brace" }
			)
			-- a level 30 Titan hero with one Colossus skill (allowed as a cross-class skill now)
			local high = hero(
				"Titan",
				30,
				{ PunchCombo = 1, LiftAndThrow = 1, GroundSlam = 1, ShrinkDodge = 3 },
				{ "GroundSlam", "ShrinkDodge" }
			)
			-- a level 30 Juggernaut hero with three Colossus skills and one Volt skill: only one more fits (crossMax 2)
			local many = hero("Juggernaut", 30, {
				GauntletSmash = 1,
				Unstoppable = 1,
				ShockwaveStomp = 1,
				Grow = 1,
				CarToss = 1,
				ThunderClap = 1,
				ArcFlash = 1,
			}, { "Grow", "CarToss", "ThunderClap" })
			local volt = hero(
				"Volt",
				30,
				{ ZapBolt = 1, ChainLightning = 1, DashStrike = 1 },
				{ "ChainLightning" }
			)
			p.characters = { low, high, many, volt }
			local out = ProfileSchema.load(p)
			local a, b, c, d = out.characters[1], out.characters[2], out.characters[3], out.characters[4]
			check(
				a.classId == "Shapeshifter" and a.startSet == "Colossus",
				"a Colossus hero is a Shapeshifter"
			)
			check(
				a.ranks.GroundSlam == nil and a.ranks.Brace == nil,
				"its Titan borrows under level 25 are unlearned"
			)
			check(a.ranks.GiantStride == 2 and a.ranks.BoulderFist == 1, "its own skills stay")
			check(a.mods.GroundSlam == nil and a.mods.GiantStride ~= nil, "the dropped skills' mods go")
			check(
				#a.loadouts[1].skills == 1 and a.loadouts[1].skills[1] == "GiantStride",
				"and their loadout slots"
			)
			check(a.respecAt == 0, "a free respec")
			check(
				b.classId == "Powerhouse" and b.ranks.ShrinkDodge == 3,
				"a level 30 hero keeps one cross-class skill"
			)
			check(b.loadouts[1].skills[2] == "ShrinkDodge", "still in its loadout")
			local kept = 0
			for _, id in { "Grow", "CarToss", "ThunderClap" } do
				if c.ranks[id] then
					kept += 1
				end
			end
			check(
				c.ranks.ArcFlash == 1 and kept == 1,
				"cross-class stays at crossMax (" .. kept .. " Size kept)"
			)
			check(
				d.respecAt == 2 ^ 31 and d.ranks.ChainLightning == 1,
				"a hero of another class is untouched"
			)
			local R = A.rankCredits
			local refund = (R[1] + R[2]) + R[1] + 2 * R[1]
			check(out.currency.credits == 1000 + refund, "Credits refunded (" .. out.currency.credits .. ")")
			-- after v17 the rules agree with what is left
			for _, ch in { a, b, c } do
				check(
					AbilityRules.crossBorrowed(Config, ch.ranks, ch.startSet) <= A.crossMax,
					ch.startSet .. " is within the cross-class limit"
				)
				for id, r in ch.ranks do
					local row = A.list[id]
					if r > 0 and row and row.set ~= ch.startSet then
						check(
							AbilityRules.setUnlocked(Config, ch.level, row.set, ch.startSet),
							id .. " is open to it"
						)
					end
				end
			end
			-- repair keeps the learned ranks as saved (no Storm starters added to a hero of another path)
			check(a.ranks.ChainLightning == nil and a.ranks.ZapBolt == nil, "no Storm skills slipped in")
			-- a v17 save is not migrated twice
			local again = ProfileSchema.load(out)
			check(again.currency.credits == out.currency.credits, "no second refund")
			-- the borrow rule follows the new line: Titan borrows Beast at 15; Size and Titan are other classes
			check(
				AbilityRules.setUnlocked(Config, 15, "Beast", "Titan"),
				"Beast is a Powerhouse borrow at 15"
			)
			check(
				not AbilityRules.setUnlocked(Config, 20, "Titan", "Colossus"),
				"a Size hero borrows Titan from 25"
			)
			check(AbilityRules.isCross(Config, "Colossus", "Titan"), "Size is another class for a Titan")
		end
	)

	test("Shapeshifter: the screens and tools list the 5th class", function()
		local creator = src("src/client/Ui/CreatorScreen.luau")
		check(
			string.find(creator, "for i, id in Config.Classes.order do", 1, true) ~= nil,
			"the creator lists every class"
		)
		check(has("src/client/Ui/TestLab.luau", "for _, id in Config.Classes.order do"), "the Test Lab too")
		check(
			has("src/client/Ui/LoadoutScreen.luau", "AbilityRules.paths(Config, classId)"),
			"POWERS tabs by class"
		)
		check(
			has("src/server/Services/LoadBots.luau", "AbilityRules.archetypeOf(Config, set)"),
			"bots take any path"
		)
	end)
end
