-- The Morph path (Shapeshifter, 2026-11-21; nate: the Shapeshifter is "kinda like ant man + beast boy", Size is the
-- ant-man half, Morph the beast-boy half; tendrils and extra arms approved, Everything Left 775). Checked here:
--   * 8 original abilities numbered 177 to 184 on the Shapeshifter (its second path, the 23rd): a basic, 6 skills
--     with 2 mods and a capstone, a super; every damaging move breaks buildings and ground; the charge-up count stays
--     in range (Tendril Grab took Haymaker's)
--   * Config.Morph's forms (Skyhawk, Coilfin, Prowler, Ramhorn, Chimera) and the extra arms; Shared.MorphRules: each
--     form's basic, the capstones, Many Arms' punches, the water swap, the swim cap, which shells a device draws
--   * the server wiring (CombatService, HeroService forms, MoveGuard's swim cap, ThrowService's tendril yank), the
--     look (MorphFx: shells without shadows, per preset, under FrameProf), clips, icons, sounds, analytics
-- Called from tests/run.luau: require("./morph_test")({ test = test, check = check, Config = Config })
-- ONLY="Morph path" runs just these.

local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local AbilityRules = require("../src/shared/AbilityRules")
	local ProfileSchema = require("../src/shared/ProfileSchema")
	local CreatorRules = require("../src/shared/CreatorRules")
	local BuildingState = require("../src/shared/BuildingState")
	local HeroAnim = require("../src/shared/HeroAnim")
	local SoundPick = require("../src/shared/SoundPick")
	local Remotes = require("../src/shared/Remotes")
	local AnalyticsSchema = require("../src/shared/AnalyticsSchema")
	local MorphRules = require("../src/shared/MorphRules")
	local A = Config.Abilities
	local DS = Config.Destruction
	local M = Config.Morph

	local function src(path: string): string
		return fs.readFile(path)
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end

	local MORPH = {
		"TendrilLash",
		"WildWings",
		"ProwlerShift",
		"RamhornCharge",
		"TendrilGrab",
		"TendrilSnare",
		"ManyArms",
		"ChimeraStampede",
	}

	test("Morph path: the Shapeshifter's 2nd, 8 original moves, numbers 177 to 184", function()
		check(A.sets[23] == "Morph" and A.setName.Morph == "Morph", "the 23rd path")
		check(ProfileSchema.PATHS[23] == "Morph", "saved as the 23rd")
		check(table.find(Config.Classes.Shapeshifter.paths, "Morph") == 2, "the Shapeshifter's second")
		check(AbilityRules.archetypeOf(Config, "Morph") == "Shapeshifter", "Morph is the Shapeshifter's")
		check(AbilityRules.pathReady(Config, "Morph"), "playable")
		check(table.find(ProfileSchema.PATHS, "Morph") ~= nil, "saved by name, appended (no migration)")
		check(ProfileSchema.PATH_ARCH.Morph == "Shapeshifter", "its archetype in the save")
		check(
			CreatorRules.pickOk(Config, "Shapeshifter", "Morph", "hero", "flight"),
			"a Morph hero can be made"
		)
		check(CreatorRules.pickOk(Config, "Shapeshifter", "Morph", "villain", "speed"), "and a villain")
		check(Remotes.HeroLoadout.schema[2].max == #A.sets, "Hero.Loadout takes path 23")
		check(
			Remotes.HeroCreate.schema[4].max >= #Config.Classes.Shapeshifter.paths,
			"Hero.Create takes the 2nd"
		)
		check(A.starter.Morph ~= nil and #A.starter.Morph == 2, "starter skills")
		check(Config.Enemies.EvilTwin.twin.paths.Morph ~= nil, "the evil twin fights as Morph")
		for _, other in { "Beast", "Nature", "Colossus" } do
			local c, s = A.setColor.Morph, A.setColor[other]
			check(
				c and s and math.abs(c[1] - s[1]) + math.abs(c[2] - s[2]) + math.abs(c[3] - s[3]) > 60,
				"its colour is not " .. other .. "'s"
			)
		end
		local slots = { basic = 0, skill = 0, super = 0 }
		for i, id in MORPH do
			local row = A.list[id]
			check(row ~= nil and row.set == "Morph" and row.num == 176 + i, id .. " is number " .. 176 + i)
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
				local name = string.lower(row.name)
				for _, bad in
					{ "beast boy", "garfield", "ant-man", "venom", "symbiote", "doc ock", "chimera ant" }
				do
					check(string.find(name, bad, 1, true) == nil, id .. " is original")
				end
				check(
					row.slot == "basic" or row.slot == "skill" or row.slot == "super",
					id .. " sits in a slot (tap buttons on phones)"
				)
			end
		end
		check(slots.basic == 1 and slots.skill == 6 and slots.super == 1, "a basic, 6 skills, a super")
		check(A.list.WildWings.travel and A.list.WildWings.zeroG, "Wild Wings is the travel power (flight)")
		-- the order is by number (Sound's 169 to 176, then Morph's 177 to 184)
		local last = 0
		for _, id in A.order do
			local n = A.list[id].num
			check(n > last, id .. " in number order")
			last = n
		end
	end)

	test(
		"Morph path: the charge-up count stays in range (Tendril Grab charges, Haymaker gave it up)",
		function()
			local n, mine = 0, 0
			for _, row in A.list do
				if row.charge then
					n += 1
					if row.set == "Morph" then
						mine += 1
					end
				end
			end
			check(n >= 22 and n <= #Config.Abilities.sets + 5, string.format("in range (%d)", n))
			check(mine == 1 and A.list.TendrilGrab.charge ~= nil, "Morph's one charge-up power")
			check(A.list.Haymaker.charge == nil, "Haymaker gave its charge up")
			local titan = 0
			for _, row in A.list do
				if row.set == "Titan" and row.charge then
					titan += 1
				end
			end
			check(titan >= 1, "Titan keeps a charge-up power")
		end
	)

	test("Morph path: forms are timed shifts with their own basic and a cheap shell", function()
		for _, f in { "hawk", "coil", "prowler", "ramhorn", "chimera" } do
			local form = M.forms[f]
			check(form ~= nil and A.list[form.move] ~= nil, f .. " comes from a Morph move")
			check(form.basic ~= nil, f .. " has its own basic")
			check(#form.shell >= 6 and #form.shell <= M.maxParts, f .. " shell within the part cap")
			check(MorphRules.isForm(M, f), f .. " is a form")
		end
		check(not MorphRules.isForm(M, "tiny") and not MorphRules.isForm(M, nil), "Size's forms are not")
		check(MorphRules.partsOf(M, "chimera", 3) <= M.maxParts + #M.armShell, "arms add at most the arm set")
		check(#M.armShell == 12, "three pairs of arms, two pieces each side")
		check(M.draw.low < M.draw.medium and M.draw.medium < M.draw.high, "fewer shells on weaker presets")
		check(M.draw.low <= 4, "phones draw few others' shells")
		-- each shift: a form, a scale and seconds
		for id, f in { ProwlerShift = "prowler", RamhornCharge = "ramhorn", ChimeraStampede = "chimera" } do
			local form, scale, dur = MorphRules.shiftOf(AbilityRules.effective(Config, id, 1))
			check(form == f and scale >= 1 and dur > 0, id .. " shifts into " .. f)
		end
		local _, cs = MorphRules.shiftOf(AbilityRules.effective(Config, "ChimeraStampede", 1))
		check(cs >= 2.5, "the Chimera is giant")
		local wf = MorphRules.shiftOf(AbilityRules.effective(Config, "WildWings", 1))
		check(wf == "hawk", "Wild Wings is the Skyhawk")
	end)

	test("Morph path: MorphRules.apply (each form's basic, capstones, arms, the water swap)", function()
		local function basic(form, arms, formEff)
			local e = AbilityRules.effective(Config, "TendrilLash", 1)
			return MorphRules.apply(M, e, form, arms, formEff, false)
		end
		local plain = basic(nil, 0, nil)
		check(plain.morphForm == nil and #plain.hits == 3, "the tendril lash outside a form")
		local hawk = basic("hawk", 0, nil)
		check(
			hawk.morphForm == "hawk" and hawk.hits == nil and hawk.shape == "nova",
			"the Skyhawk's dive bomb"
		)
		check(hawk.slam and (hawk.structDmg or 0) > 0, "it slams down and breaks the ground")
		local prow = basic("prowler", 0, nil)
		check(#prow.hits == 4, "the Prowler's claw combo")
		local ram = basic("ramhorn", 0, nil)
		check(
			#ram.hits == 1 and ram.status == "knockback" and ram.knock ~= nil,
			"the Ramhorn's one heavy butt"
		)
		local chim = basic("chimera", 0, nil)
		check(chim.range > plain.range, "the Chimera swipes wider")
		-- a stronger lash (gear, buffs) makes a stronger form basic, in the same ratio
		local strong = AbilityRules.effective(Config, "TendrilLash", 1)
		strong.coeff *= 1.5
		MorphRules.apply(M, strong, "ramhorn", 0, nil, false)
		check(strong.coeff > ram.coeff, "a stronger lash makes a stronger form basic")
		check(math.abs(ram.coeff - (plain.coeff / plain.hits[1]) * ram.hits[1]) < 1e-9, "the same ratio")
		-- capstones
		local flurry = basic("prowler", 0, { flurry = 1 })
		check(#flurry.hits == 5, "Claw Flurry ends with a pounce")
		local dive = basic("hawk", 0, { diveStun = 0.8 })
		check(dive.status2 == "stun" and dive.status2Dur == 0.8, "Talon Dive stuns")
		-- Many Arms
		local arms = basic(nil, 2, nil)
		check(#arms.hits == 5 and arms.morphArms == 2, "two more punches with two pairs of arms")
		local arms3 = basic("prowler", 3, nil)
		check(#arms3.hits == 7, "arms stack on a form's combo too")
		-- not Morph: untouched
		local other = AbilityRules.effective(Config, "Haymaker", 1)
		local before = other.coeff
		MorphRules.apply(M, other, "prowler", 3, nil, false)
		check(other.coeff == before and other.morphForm == nil, "other paths untouched")
		-- the water swap
		local dry = MorphRules.apply(M, AbilityRules.effective(Config, "WildWings", 1), nil, 0, nil, false)
		check(dry.form == "hawk" and dry.zeroG, "flies on land")
		local wet = MorphRules.apply(M, AbilityRules.effective(Config, "WildWings", 1), nil, 0, nil, true)
		check(wet.form == "coil" and wet.zeroG == nil and wet.staminaFree == nil, "swims in the water")
		check(wet.extra[1][1] == "swim" and wet.extra[1][2] > 0, "with a swim buff")
		local fast = MorphRules.apply(M, AbilityRules.effective(Config, "WildWings", 3, 2), nil, 0, nil, true)
		local slow = MorphRules.apply(M, AbilityRules.effective(Config, "WildWings", 3, 1), nil, 0, nil, true)
		check(fast.extra[1][2] > slow.extra[1][2], "Swift Wings swims faster too")
	end)

	test("Morph path: the swim cap and which shells a device draws", function()
		check(MorphRules.swimMult(0.8, false) == 1, "no swim cap on land")
		check(math.abs(MorphRules.swimMult(0.8, true) - 1.8) < 1e-9, "the swim share in the water")
		check(MorphRules.swimMult(-5, true) == 1, "never slower")
		local list = {}
		for i = 1, 30 do
			table.insert(list, { i, (31 - i) * 100, i == 1 })
		end
		local set = MorphRules.drawSet(M, "low", list)
		local n = 0
		for _ in set do
			n += 1
		end
		check(set[1] and n == M.draw.low + 1, "its own and the nearest " .. M.draw.low .. " (" .. n .. ")")
		check(set[30] and set[29], "the nearest others")
		local hi = MorphRules.drawSet(M, "high", list)
		n = 0
		for _ in hi do
			n += 1
		end
		check(n == M.draw.high + 1, "more on high")
		local unk = MorphRules.drawSet(M, "nonsense", list)
		n = 0
		for _ in unk do
			n += 1
		end
		check(n == M.draw.medium + 1, "an unknown preset draws medium")
	end)

	test("Morph path: the super is crazy damage and destruction; fair in PvP", function()
		local sup = AbilityRules.effective(Config, "ChimeraStampede", 1)
		local total = sup.coeff * (sup.duration / sup.tick) + (sup.endCoeff or 0)
		local best = 0
		for _, id in MORPH do
			if A.list[id].slot == "skill" then
				local e = AbilityRules.effective(Config, id, 1)
				best = math.max(best, (e.coeff or 0) + (e.endCoeff or 0))
			end
		end
		check(total > best * 3, string.format("out-damages any skill by far (%.1f vs %.1f)", total, best))
		check(
			BuildingState.abilityStruct(DS, A.list.ChimeraStampede)
				>= DS.superStruct * (DS.superStructMult or 1),
			"a super's destruction"
		)
		check(
			A.list.ChimeraStampede.structAtEnd and A.list.ChimeraStampede.tickStruct > 0,
			"tramples the block"
		)
		check(
			A.list.RamhornCharge.structDmg >= 2000 and A.list.RamhornCharge.through,
			"the charge smashes walls"
		)
		for _, id in { "TendrilGrab", "TendrilSnare", "ChimeraStampede" } do
			check(A.list[id].pvpCC ~= nil and A.list[id].pvpCC <= 1, id .. " holds a player at most a second")
		end
		check(
			has("src/server/Services/CombatService.luau", "PvpRules compression"),
			"PvP compression applies"
		)
	end)

	test("Morph path: the server wiring (CombatService, HeroService, MoveGuard, ThrowService)", function()
		local cs = "src/server/Services/CombatService.luau"
		check(has(cs, "MorphRules.apply("), "the server builds the form's basic")
		check(has(cs, "MorphRules.shiftOf(eff)"), "moves shift the hero")
		check(has(cs, "HeroService.adapt(hero)"), "Adapt on each shift")
		check(has(cs, "Config.Morph.arms.swing"), "hold and punch: a swing gains from the arms")
		check(has(cs, "CombatService.yankHook(hero, at"), "a missed grab pulls a car or prop")
		check(
			has("src/server/Services/ThrowService.luau", "CombatService.yankHook = function"),
			"the yank hook"
		)
		local hs = src("src/server/Services/HeroService.luau")
		check(string.find(hs, "swim = 262144", 1, true) ~= nil, "the swim buff reaches the device")
		check(string.find(hs, "arms = 524288", 1, true) ~= nil, "the arms buff reaches the device")
		check(
			string.find(hs, 'Status.remove(hero.status, "swim")', 1, true) ~= nil,
			"a new form ends the swim"
		)
		check(
			has("src/server/Services/MoveGuard.luau", "MorphRules.swimMult("),
			"the speed budget knows swim"
		)
		check(has("src/client/Controllers/MoveController.luau", 'State.buff("swim")'), "and the device swims")
		check(has("src/client/Controllers/CombatClient.luau", "MorphRules.apply("), "the device agrees")
		check(AnalyticsSchema.EVENTS.morph_shift ~= nil, "analytics")
		check(Config.Analytics.lowPriority.morph_shift, "sampled")
	end)

	test("Morph path: every move looks, moves, sounds and shows as its own", function()
		local FM = Config.FxMoves
		local F = Config.Fx
		local cfx = src("src/client/Fx/CombatFx.luau")
		local afx = src("src/client/Fx/AbilityFx.luau")
		local flairs, hits = {}, {}
		for _, id in MORPH do
			local r = FM.moves[id]
			check(r ~= nil, id .. " has an effect recipe")
			if r then
				check(not flairs[r.flair] and not hits[r.hit], id .. " flair and hit are its own")
				flairs[r.flair], hits[r.hit] = true, true
			end
		end
		local p = F.paths.Morph
		check(p and p.super.look == "chimera", "the path look")
		for _, other in { "Beast", "Colossus", "Nature", "Dark" } do
			check(
				p.cast ~= F.paths[other].cast
					and p.mark ~= F.paths[other].mark
					and p.head ~= F.paths[other].head,
				"not " .. other .. "'s look"
			)
		end
		check(F.lib.setElement.Morph == "wildform" and F.lib.elements.wildform ~= nil, "its own particles")
		check(F.words.Morph and #F.words.Morph == 3, "Comic words")
		for _, name in
			{ "CAST.shift", "SUPER.chimera", "MARK.chomp", "HEAD.lasher", "PIECE.curl", "DASH.stampede" }
		do
			check(string.find(cfx, name .. " = function", 1, true) ~= nil, "CombatFx draws " .. name)
		end
		for _, name in
			{
				"TRAIL.pawtrail",
				"TRAIL.hoofdust",
				"TRAIL.sinew",
				"HIT.suckers",
				"HIT.updraft",
				"HIT.pawprint",
				"HIT.hornburst",
				"HIT.snatch",
				"HIT.spikebed",
				"HIT.fists",
				"HIT.trample",
				"FLAIR.feathers",
				"FLAIR.pelt",
				"FLAIR.horns",
				"FLAIR.limbs",
				"SCREEN.roar",
			}
		do
			check(string.find(afx, name .. " = function", 1, true) ~= nil, "AbilityFx draws " .. name)
		end
		local mfx = src("src/client/Fx/MorphFx.luau")
		check(string.find(mfx, "PLACEHOLDER ART", 1, true) ~= nil, "placeholder art is labelled")
		check(string.find(mfx, "CastShadow = false", 1, true) ~= nil, "shells cast no shadows")
		check(string.find(mfx, "MorphRules.drawSet(", 1, true) ~= nil, "others' shells capped per preset")
		check(string.find(mfx, 'FrameProf.wrap("MorphFx"', 1, true) ~= nil, "frame time is measured")
		check(has("src/client/Controllers/CombatClient.luau", "MorphFx.result("), "hooked for hit-stop")
		check(has("src/client/init.client.luau", "MorphFx.init()"), "booted")
		-- cast animations
		local seen = {}
		for _, id in MORPH do
			local row = A.list[id]
			local clip = HeroAnim.castClip(row, nil, 1)
			check(HeroAnim.CLIPS[clip] ~= nil, id .. " plays " .. clip)
			if row.slot ~= "basic" then
				check(HeroAnim.ABILITY_CLIPS[id] ~= nil, id .. " has its own cast clip")
				check(not seen[clip], id .. " does not share " .. clip)
				seen[clip] = true
			end
		end
		check(HeroAnim.BASIC_CLIPS.Morph and #HeroAnim.BASIC_CLIPS.Morph == 2, "a left and right lash")
		check(HeroAnim.PATH_CLIPS.Morph ~= nil, "a fallback for new rows")
		-- icons: sheet 17, after Sound's uploaded sheet 16
		for _, id in MORPH do
			local ic = Config.Icons.ability[id]
			check(ic ~= nil and ic[1] == 17, id .. " is on sheet 17")
		end
		check(Config.Icons.sheets[17].file == "icons_17.png", "the sheet's file")
		check(Config.Icons.ability.SonicClap[1] == 16, "Sound keeps its uploaded sheet 16")
		-- sounds (PLACEHOLDER SOUND until its own recordings)
		for _, m in { "cast", "super", "hit", "charge" } do
			check(
				SoundPick.resolve(Config, Config.Audio.paths.Morph[m]) ~= nil,
				"Morph " .. m .. " sound plays"
			)
		end
	end)

	test(
		"Morph path: the creatures in their Blender meshes (Config.MorphArt, Art.Morph), all or nothing",
		function()
			local roblox = require("@lune/roblox")
			local art = Config.MorphArt
			check(art ~= nil and art.set == "Morph", "Config.MorphArt (generated by art/blender/morph.py)")
			local ANIMS = {
				leg1 = true,
				leg2 = true,
				leg3 = true,
				leg4 = true,
				wingL = true,
				wingR = true,
				tail = true,
				seg1 = true,
				seg2 = true,
				seg3 = true,
				seg4 = true,
				seg5 = true,
			}
			local model = roblox.deserializeModel(fs.readFile("art/models/Morph.rbxm"))[1]
			local names = {}
			for _, f in { "hawk", "coil", "prowler", "ramhorn", "chimera", "arms" } do
				local rows = art.forms[f]
				check(rows ~= nil and #rows >= 4, f .. " has its meshes")
				check(#rows <= M.maxParts, f .. " within the part cap (phones)")
				local tris = 0
				for _, m in rows or {} do
					check(names[m.name] == nil, m.name .. " is named once")
					names[m.name] = true
					tris += m.tris
					check(m.size[1] > 0.1 and m.size[2] > 0.1 and m.size[3] > 0.1, m.name .. " has a size")
					if f == "arms" then
						check(
							m.anim ~= nil and string.match(m.anim, "^arm%d$") ~= nil,
							m.name .. " jabs as an arm"
						)
					else
						check(m.anim == nil or ANIMS[m.anim], m.name .. " moves the way MorphFx knows")
					end
					if
						m.anim
						and (
							string.sub(m.anim, 1, 3) == "leg"
							or m.anim == "tail"
							or string.sub(m.anim, 1, 4) == "wing"
						)
					then
						check(m.pivot ~= nil, m.name .. " turns about its own joint")
					end
					local mp = model:FindFirstChild(m.name, true)
					check(mp ~= nil and mp:IsA("MeshPart"), m.name .. " is imported in Art.Morph")
					check(mp ~= nil and string.match(mp.MeshId, "%d+$") ~= nil, m.name .. " has a mesh id")
					local sa = mp and mp:FindFirstChildOfClass("SurfaceAppearance")
					check(sa ~= nil, m.name .. " keeps its baked maps")
				end
				-- (the Chimera is the super: 8 meshes at 3x, one hero at a time for its 10 s)
				check(
					tris <= (if f == "chimera" then 11000 else 8000),
					f .. " stays light for phones: " .. tris
				)
				-- forms keep the size a player sees in PvP: feet on the ground (3 under the root), never wider than the
				-- part shell by much
				if f ~= "arms" and f ~= "hawk" and f ~= "coil" then
					local low = math.huge
					for _, m in rows do
						low = math.min(low, m.offset[2] - m.size[2] / 2)
					end
					check(math.abs(low + 3) < 0.15, f .. " stands on the ground: " .. low)
				end
			end
			-- the ready check: every mesh or none
			local all = function(_: string): boolean
				return true
			end
			local none = function(_: string): boolean
				return false
			end
			local missing = art.forms.prowler[2].name
			local some = function(n: string): boolean
				return n ~= missing
			end
			check(MorphRules.artReady(art, "prowler", all), "drawn once every mesh is in")
			check(not MorphRules.artReady(art, "prowler", none), "the part shell until then")
			check(not MorphRules.artReady(art, "prowler", some), "one mesh missing keeps the part shell")
			check(not MorphRules.artReady(art, "tiny", all), "only Morph's forms")
			check(
				MorphRules.artCount(art, "arms", 1) == 2 and MorphRules.artCount(art, "arms", 3) == 6,
				"2 arms a pair"
			)
			check(MorphRules.artCount(art, "chimera") <= M.maxParts, "the chimera within the cap")
			local fx = src("src/client/Fx/MorphFx.luau")
			check(
				string.find(fx, "MorphRules.artReady(ART, form, hasMesh)", 1, true) ~= nil,
				"MorphFx checks the form"
			)
			check(
				string.find(fx, 'MorphRules.artReady(ART, "arms", hasMesh)', 1, true) ~= nil,
				"and the arms"
			)
			check(
				string.find(fx, "Enum.AlphaMode.Overlay", 1, true) ~= nil,
				"the maps overlay the hero's colour"
			)
			check(string.find(fx, "CastShadow = false", 1, true) ~= nil, "no shadows on phones")
			check(has("src/shared/MeshFix.luau", '"Morph", --'), "MeshFix turns the set (meshturns.json)")
			check(has("default.project.json", "art/models/Morph.rbxm"), "Rojo maps Art.Morph")
		end
	)
end
