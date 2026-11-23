-- The Sound path (Elemental, 2026-11-21; nate: "I feel like we are missing shapeshifting, sound, energy,
-- magnetism", the Mix pick). Checked here:
--   * 8 original abilities numbered 169 to 176 on the Elemental (its seventh path, the 22nd): a basic, a travel move,
--     skills with 2 mods and a capstone, a super; every damaging move breaks buildings and ground; Bassquake
--     out-damages any skill by far and breaks the block ring by ring; Shatter Shriek is its one charge-up (Frost's Shatter gave its up), so the count
--     stays in the spec's range
--   * Shared.SoundRules: Bassquake's rings, Echo Pulse's exposure, the reveal pick and who sees it, the shake, the
--     analytics bucket, the loudness cap
--   * the server wiring (CombatService: exposure, rings, ring breaks; CastPlan's xray for robots only; Thorns-style
--     reflect for Sonic Shield), every move's own look, cast clip, icon and sound row
--   * comfort and phones: the shake goes through CameraController.shake (Reduce motion), the outlines are capped per
--     preset well under Roblox's 31 Highlights, the move rows are capped and big booms duck, 7 Elemental tabs fit
-- Called from tests/run.luau: require("./sound_test")({ test = test, check = check, Config = Config })
-- ONLY="Sound path" runs just these.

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
	local SoundRules = require("../src/shared/SoundRules")
	local A = Config.Abilities
	local DS = Config.Destruction

	local function src(path: string): string
		return fs.readFile(path)
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end

	local SOUND = {
		"SonicClap",
		"Supersonic",
		"BassDrop",
		"ShatterShriek",
		"Resonance",
		"EchoPulse",
		"SonicShield",
		"Bassquake",
	}

	test("Sound path: the Elemental's 7th, 8 original moves, numbers 169 to 176", function()
		check(A.sets[22] == "Sound" and A.setName.Sound == "Sound", "the 22nd path")
		check(table.find(Config.Classes.Elemental.paths, "Sound") == 7, "the Elemental's seventh")
		check(AbilityRules.archetypeOf(Config, "Sound") == "Elemental", "Sound is the Elemental's")
		check(AbilityRules.pathReady(Config, "Sound"), "playable")
		check(ProfileSchema.PATHS[22] == "Sound", "saved by name, appended (no migration)")
		check(ProfileSchema.PATH_ARCH.Sound == "Elemental", "its archetype in the save")
		check(CreatorRules.pickOk(Config, "Elemental", "Sound", "hero", "flight"), "a Sound hero can be made")
		check(CreatorRules.pickOk(Config, "Elemental", "Sound", "villain", "speed"), "and a villain")
		check(Remotes.HeroLoadout.schema[2].max == #A.sets, "Hero.Loadout takes path 22")
		check(
			Remotes.HeroCreate.schema[4].max >= #Config.Classes.Elemental.paths,
			"Hero.Create takes the Elemental's 7th"
		)
		check(A.starter.Sound ~= nil and #A.starter.Sound == 2, "starter skills")
		check(Config.Enemies.EvilTwin.twin.paths.Sound ~= nil, "the evil twin fights as Sound")
		local c = A.setColor.Sound
		check(c ~= nil and #c == 3, "its colour")
		local slots = { basic = 0, skill = 0, super = 0 }
		for i, id in SOUND do
			local row = A.list[id]
			check(row ~= nil and row.set == "Sound" and row.num == 168 + i, id .. " is number " .. 168 + i)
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
					check(BuildingState.abilityStruct(DS, row) > 0, id .. " breaks buildings and ground")
				end
				-- original names only: nothing from real shows, films or comics about sound
				local name = string.lower(row.name)
				for _, bad in
					{ "canary cry", "banshee", "sonic the", "echo location", "black canary", "siren" }
				do
					check(string.find(name, bad, 1, true) == nil, id .. " is original")
				end
				check(
					row.slot == "basic" or row.slot == "skill" or row.slot == "super",
					id .. " sits in a tap slot"
				)
			end
		end
		check(slots.basic == 1 and slots.skill == 6 and slots.super == 1, "a basic, 6 skills, a super")
		check(
			A.list.Supersonic.travel and A.list.Supersonic.shape == "dash",
			"Supersonic is the travel power"
		)
	end)

	test(
		"Sound path: one charge-up (Shatter Shriek), Frost's Shatter gave its up, the count stays in range",
		function()
			local n, mine = 0, 0
			for _, row in A.list do
				if row.charge then
					n += 1
					if row.set == "Sound" then
						mine += 1
					end
				end
			end
			check(n >= 22 and n <= #Config.Abilities.sets + 5, string.format("about 24 (%d)", n))
			check(mine == 1 and A.list.ShatterShriek.charge ~= nil, "Sound's one charge-up power")
			check(A.list.Shatter.charge == nil and A.list.FrostNova.charge ~= nil, "Frost keeps Frost Nova's")
		end
	)

	test("Sound path: Bassquake does crazy damage and breaks the block ring by ring", function()
		local sup = A.list.Bassquake
		check(sup.slot == "super" and sup.shape == "field", "a field super")
		local total = sup.coeff * (sup.duration / sup.tick) + (sup.endCoeff or 0)
		local best = 0
		for _, id in SOUND do
			if A.list[id].slot == "skill" then
				local e = AbilityRules.effective(Config, id, 1)
				local ticks = if e.tick and e.duration then e.duration / e.tick else 1
				best = math.max(best, (e.coeff or 0) * ticks + (e.endCoeff or 0))
			end
		end
		check(total > best * 2.5, string.format("out-damages any skill by far (%.1f vs %.1f)", total, best))
		check(
			BuildingState.abilityStruct(DS, sup) >= DS.superStruct * (DS.superStructMult or 1),
			"a super's destruction"
		)
		check(
			sup.rings and sup.rings >= 3 and sup.ringStruct and sup.ringStruct > 0,
			"every ring breaks walls"
		)
		local base = AbilityRules.effective(Config, "Bassquake", 5, 1)
		local cap = AbilityRules.effective(Config, "Bassquake", 5, 1, { sup.cap })
		check((cap.endCoeff or 0) > (base.endCoeff or 0), "Encore's last drop hits harder")
		check(A.list.ShatterShriek.structDmg >= 1000, "Shatter Shriek shatters walls")
		check(
			A.list.Resonance.structAtEnd and (A.list.Resonance.tickStruct or 0) > 0,
			"Resonance shakes then breaks"
		)
		check(A.list.BassDrop.structDmg >= 500, "Bass Drop cracks the street")
	end)

	test("Sound path: SoundRules (rings, exposure, reveal, shake, loudness)", function()
		-- rings grow out to the whole radius and never past it
		check(SoundRules.ringRadius(34, 1, 4) == 8.5, "the first ring is a quarter out")
		check(SoundRules.ringRadius(34, 4, 4) == 34, "the last reaches the edge")
		check(SoundRules.ringRadius(34, 9, 4) == 34, "never past it")
		check(SoundRules.ringRadius(14, 3, nil) == 14, "no rings: the whole radius every tick")
		-- exposure: robots take more, a weaker or shorter mark never wins
		local book = {}
		SoundRules.expose(book, 5, 0.25, 10)
		SoundRules.expose(book, 5, 0.12, 4)
		check(book[5].value == 0.25 and book[5].untilT == 10, "the stronger, longer mark stays")
		check(math.abs(SoundRules.exposeMult(book, 5, 3) - 1.25) < 1e-9, "25% more while marked")
		check(SoundRules.exposeMult(book, 5, 10) == 1 and SoundRules.exposeMult(book, 6, 3) == 1, "then none")
		SoundRules.sweep(book, 11)
		check(book[5] == nil, "ended marks are swept")
		-- reveal: the nearest robots first, capped
		local hits = {
			{ 1, 10, false, false, 30, 0, 0 },
			{ 2, 10, false, false, 5, 0, 0 },
			{ 3, 10, false, false, 12, 0, 0 },
		}
		local ids = SoundRules.revealPick(hits, 0, 0, 0, 2)
		check(#ids == 2 and ids[1] == 2 and ids[2] == 3, "the two nearest")
		check(SoundRules.seesReveal(7, 7, {}), "the caster sees them")
		check(SoundRules.seesReveal(7, 8, { [7] = true }), "a squad mate sees them")
		check(not SoundRules.seesReveal(7, 9, {}), "nobody else")
		local R = Config.Fx.sound.reveal
		check(R.low <= R.medium and R.medium <= R.high and R.high <= 16, "capped per preset, far under 31")
		-- shake: strong up close, nothing at range, a big one harder
		local S = Config.Fx.sound.shake
		local _, near = SoundRules.shake(S, 0, false)
		local _, bigNear = SoundRules.shake(S, 0, true)
		local _, far = SoundRules.shake(S, S.range, true)
		check(near > 0.3 and bigNear > near and far == 0, "strong close, fading out")
		check(SoundRules.foundBucket(0) == "none" and SoundRules.foundBucket(3) == "few", "buckets")
		check(SoundRules.foundBucket(9) == "many", "many")
		check(SoundRules.volume({ volume = 2 }, 0.8) == 0.8, "loudness capped")
	end)

	test("Sound path: the server wiring (exposure, rings, xray, reflect, analytics)", function()
		local cs = src("src/server/Services/CombatService.luau")
		check(string.find(cs, "SoundRules.exposeMult(", 1, true) ~= nil, "found robots take more")
		check(string.find(cs, "SoundRules.ringRadius(", 1, true) ~= nil, "Bassquake's rings")
		check(string.find(cs, "eff.ringStruct", 1, true) ~= nil, "every ring breaks buildings")
		check(string.find(cs, "SoundRules.sweep(", 1, true) ~= nil, "marks are swept")
		check(string.find(cs, "h.c.id < PVP_BASE", 1, true) ~= nil, "robots only are exposed")
		check(has("src/shared/CastPlan.luau", "eff.xray"), "Echo Pulse finds robots through walls")
		check(A.list.EchoPulse.xray and A.list.EchoPulse.reveal, "xray and reveal")
		check(A.list.SonicShield.reflect and A.list.SonicShield.reflect > 0, "the shield throws shots back")
		check(AnalyticsSchema.EVENTS.sound_echo ~= nil, "analytics")
		check(Config.Analytics.lowPriority.sound_echo, "sampled")
		-- PvP: holds under pvpCC
		for _, id in SOUND do
			local row = A.list[id]
			if row.stun or row.status == "knockup" then
				check(row.pvpCC ~= nil, id .. "'s crowd control is capped in PvP")
			end
		end
	end)

	test("Sound path: every move looks, moves, sounds and shows as its own", function()
		local M = Config.FxMoves
		local F = Config.Fx
		local cfx = src("src/client/Fx/CombatFx.luau")
		local afx = src("src/client/Fx/AbilityFx.luau")
		local flairs, hits = {}, {}
		for _, id in SOUND do
			local r = M.moves[id]
			check(r ~= nil, id .. " has an effect recipe")
			if r then
				check(not flairs[r.flair] and not hits[r.hit], id .. " flair and hit are its own")
				flairs[r.flair], hits[r.hit] = true, true
			end
		end
		local p = F.paths.Sound
		check(
			p and p.piece == "note" and p.mark == "soundwave" and p.super.look == "bassquake",
			"the path look"
		)
		for _, other in { "Volt", "Tide", "Frost", "Fire", "Earth", "Nature" } do
			check(
				p.cast ~= F.paths[other].cast
					and p.mark ~= F.paths[other].mark
					and p.head ~= F.paths[other].head
					and p.piece ~= F.paths[other].piece,
				"not " .. other .. "'s look"
			)
		end
		check(F.lib.setElement.Sound == "sonic" and F.lib.elements.sonic ~= nil, "its own particles")
		check(F.lib.kinds.ripple ~= nil and F.lib.kinds.eqspark ~= nil, "ripples and equalizer sparks")
		check(F.words.Sound and #F.words.Sound == 3, "Comic words")
		for _, name in { "eqbars", "subwoofer", "shriek", "tuningfork", "sonar", "speakerdome" } do
			check(table.find(FxPlan.CASTS, name) ~= nil, name .. " is a cast")
			check(
				string.find(cfx, "CAST." .. name .. " = function", 1, true) ~= nil,
				"CombatFx draws CAST." .. name
			)
		end
		check(string.find(cfx, "SUPER.bassquake = function", 1, true) ~= nil, "the speaker stack drop")
		check(string.find(cfx, "MARK.soundwave = function", 1, true) ~= nil, "sound-wave marks")
		check(string.find(cfx, "HEAD.soundring = function", 1, true) ~= nil, "sound-ring shots")
		check(string.find(cfx, "PIECE.note = function", 1, true) ~= nil, "musical-note pieces")
		check(string.find(cfx, "DASH.sonicboom = function", 1, true) ~= nil, "the sonic boom dash")
		for _, name in
			{
				"TRAIL.notes",
				"TRAIL.machrings",
				"HIT.eqpop",
				"HIT.boomring",
				"HIT.subthump",
				"HIT.windowshatter",
				"HIT.hum",
				"HIT.ping",
				"HIT.deflect",
				"HIT.bassring",
				"FLAIR.clap",
				"FLAIR.machburst",
				"FLAIR.stamp",
				"FLAIR.scream",
				"FLAIR.fork",
				"FLAIR.sonarsweep",
				"FLAIR.speakers",
				"SCREEN.equalizer",
			}
		do
			check(string.find(afx, name .. " = function", 1, true) ~= nil, "AbilityFx draws " .. name)
		end
		-- every hit: a sound-wave ring and a shake that respects Reduce motion; Echo Pulse's capped outlines
		local sfx = src("src/client/Fx/SoundFx.luau")
		check(string.find(sfx, "CameraController.shake(", 1, true) ~= nil, "shakes through the camera")
		check(
			has("src/client/Controllers/CameraController.luau", "reduceMotion"),
			"which drops shakes with Reduce motion"
		)
		check(string.find(sfx, "waveRing(", 1, true) ~= nil, "a ring on every hit")
		check(
			string.find(sfx, "SF.reveal[QualityController.name]", 1, true) ~= nil,
			"outlines capped per preset"
		)
		check(string.find(sfx, "SoundRules.seesReveal(", 1, true) ~= nil, "for the caster and the squad")
		check(string.find(sfx, "PLACEHOLDER ART", 1, true) ~= nil, "placeholder art is labelled")
		check(string.find(sfx, "FxLib.emit(", 1, true) ~= nil, "particles through the effects budget")
		check(string.find(sfx, 'Juice.move(row.id, "ring"', 1, true) ~= nil, "a thump on every ring")
		local cc = src("src/client/Controllers/CombatClient.luau")
		check(string.find(cc, "SoundFx.result(row, r, K,", 1, true) ~= nil, "hooked")
		check(string.find(cc, "SoundFx.heroHit(", 1, true) ~= nil, "the shield's bounce-back")
		-- cast animations
		local seen = {}
		for _, id in SOUND do
			local row = A.list[id]
			local clip = HeroAnim.castClip(row, nil, 1)
			check(HeroAnim.CLIPS[clip] ~= nil, id .. " plays " .. clip)
			if row.slot ~= "basic" then
				check(HeroAnim.ABILITY_CLIPS[id] ~= nil, id .. " has its own cast clip")
				check(not seen[clip], id .. " does not share " .. clip)
				seen[clip] = true
			end
		end
		check(HeroAnim.BASIC_CLIPS.Sound and #HeroAnim.BASIC_CLIPS.Sound == 2, "a left and right clap")
		check(HeroAnim.PATH_CLIPS.Sound ~= nil, "a fallback for new rows")
		-- icons: a fresh sheet after Dark's sheet 15
		for _, id in SOUND do
			local ic = Config.Icons.ability[id]
			check(ic ~= nil and ic[1] == 16, id .. " is on sheet 16")
		end
		check(Config.Icons.sheets[16].file == "icons_16.png", "sheet 16")
	end)

	test("Sound path: every move has its own sound, capped, with ducking (PLACEHOLDER SOUND)", function()
		local AU = Config.Audio
		for _, m in { "cast", "super", "hit", "charge" } do
			check(SoundPick.resolve(Config, AU.paths.Sound[m]) ~= nil, "Sound " .. m .. " sound plays")
		end
		check(AU.moveCap and AU.moveCap <= 1.2, "a loudness cap") -- 1.2 since 2026-11-23 (nate: powers silent)
		local keys = {}
		for _, id in SOUND do
			local rows = AU.moves[id]
			check(rows ~= nil, id .. " has its own sound rows")
			local row = A.list[id]
			local main = if row.slot == "super" then "super" else "cast"
			check(rows and (rows[main] ~= nil or row.slot == "basic"), id .. " has its own " .. main)
			for moment, s in rows or {} do
				check(SoundPick.resolve(Config, s) ~= nil, id .. " " .. moment .. " plays")
				check(s.volume <= AU.moveCap, id .. " " .. moment .. " stays under the cap")
				local key = tostring(s.clip) .. "@" .. tostring(s.clipPitch)
				check(not keys[key], id .. " " .. moment .. " is its own sound (" .. key .. ")")
				keys[key] = true
			end
		end
		check(AU.moves.Bassquake.ring and AU.moves.Bassquake.ring.boom, "the drop's beats duck")
		check(AU.moves.Resonance.done ~= nil, "Resonance's shatter")
		check(has("src/client/Controllers/AudioController.luau", "spec.boom"), "booms duck the music")
		check(has("src/client/Fx/Juice.luau", "A.moveCap"), "Juice caps the move rows")
	end)

	test("Sound path: phones fit seven Elemental tabs", function()
		check(
			#AbilityRules.paths(Config, "Elemental") >= 7,
			"seven Elemental paths or more (Magnetism the eighth)"
		)
		check(
			has("src/client/Ui/LoadoutScreen.luau", "#AbilityRules.paths(Config, tabsClass) > 5"),
			"seven tabs take the narrow phone layout"
		)
		-- the smallest phone (iPhone SE, 667 wide): seven tabs stay wider than the tap minimum
		local tabsW = 667 * 0.94 - 20 -- the panel is 94% wide, the tab row 20 px narrower
		check((tabsW / 7) - 6 >= Config.Ui.phone.minTap, "each tab stays tap-sized")
	end)
end
