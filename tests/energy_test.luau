-- The Energy path (Elemental, id Energy, 2026-11-21; nate: "I feel like we are missing shapeshifting, sound,
-- energy, magnetism", the Mix pick): raw kinetic and cosmic energy the hero takes in and lets go, magenta-white
-- plasma, hexagon cells and flat shock rings (never Volt's lightning, the Mystic's Light or the Martial Artist's ki).
-- Checked here:
--   * 8 original abilities numbered 209 to 216 (201 to 208 are kept for the Mimic path) on the Elemental (its ninth
--     path): a basic, a travel move, 5 skills with 2 mods and a capstone, a super; every damaging move breaks
--     buildings and ground; Go Nova out-damages any skill by far and wrecks the block; Energy Lance is its one
--     charge-up and nothing gave one up (the count's cap is paths + 5 since 2026-11-21)
--   * Shared.EnergyRules: the store (after mitigation, capped), the release, Burn Bright's detonations, the pitch
--   * the server wiring (HeroService stores, CombatService releases, detonates and primes, ThrowService flies the
--     primed thing), fair in PvP (pvpCC caps; the store counts what was really taken)
--   * every move's own look, cast clip, icon (its own sheet, 20 or later) and sound row; phones: caps per preset,
--     nine Elemental tabs at the tap minimum
-- Called from tests/run.luau: require("./energy_test")({ test = test, check = check, Config = Config })
-- ONLY="Energy path" runs just these.

local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local AbilityRules = require("../src/shared/AbilityRules")
	local ProfileSchema = require("../src/shared/ProfileSchema")
	local CreatorRules = require("../src/shared/CreatorRules")
	local BuildingState = require("../src/shared/BuildingState")
	local ChargeRules = require("../src/shared/ChargeRules")
	local FxPlan = require("../src/shared/FxPlan")
	local HeroAnim = require("../src/shared/HeroAnim")
	local SoundPick = require("../src/shared/SoundPick")
	local Remotes = require("../src/shared/Remotes")
	local AnalyticsSchema = require("../src/shared/AnalyticsSchema")
	local EnergyRules = require("../src/shared/EnergyRules")
	local A = Config.Abilities
	local DS = Config.Destruction

	local function src(path: string): string
		return fs.readFile(path)
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end

	local ENERGY = {
		"KineticBolt",
		"PulseBound",
		"KineticSink",
		"PrimedPitch",
		"EnergyLance",
		"HexBarrier",
		"BurnBright",
		"GoNova",
	}

	test("Energy path: the Elemental's 9th, 8 original moves, numbers 209 to 216", function()
		local at = table.find(A.sets, "Energy")
		check(
			at ~= nil and at == #A.sets and A.setName.Energy == "Energy",
			"the newest path, shown as Energy"
		)
		check(table.find(Config.Classes.Elemental.paths, "Energy") == 9, "the Elemental's ninth")
		check(AbilityRules.archetypeOf(Config, "Energy") == "Elemental", "Energy is the Elemental's")
		check(AbilityRules.pathReady(Config, "Energy"), "playable")
		check(ProfileSchema.PATHS[at :: number] == "Energy", "saved by name, appended (no migration)")
		check(ProfileSchema.PATH_ARCH.Energy == "Elemental", "its archetype in the save")
		check(
			CreatorRules.pickOk(Config, "Elemental", "Energy", "hero", "flight"),
			"an Energy hero can be made"
		)
		check(CreatorRules.pickOk(Config, "Elemental", "Energy", "villain", "speed"), "and a villain")
		check(Remotes.HeroLoadout.schema[2].max == #A.sets, "Hero.Loadout takes every path")
		check(Remotes.HeroCreate.schema[4].max >= 9, "Hero.Create takes the 9th")
		check(A.starter.Energy ~= nil and #A.starter.Energy == 2, "starter skills")
		check(Config.Enemies.EvilTwin.twin.paths.Energy ~= nil, "the evil twin fights as Energy")
		local slots = { basic = 0, skill = 0, super = 0 }
		for i, id in ENERGY do
			local row = A.list[id]
			check(row ~= nil and row.set == "Energy" and row.num == 208 + i, id .. " is number " .. 208 + i)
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
				-- original names only: nothing from real shows, films or comics about energy
				local name = string.lower(row.name)
				for _, bad in
					{ "kamehameha", "spirit bomb", "rasengan", "gambit", "sentry", "captain marvel" }
				do
					check(string.find(name, bad, 1, true) == nil, id .. " is original")
				end
			end
		end
		check(slots.basic == 1 and slots.skill == 6 and slots.super == 1, "a basic, 6 skills, a super")
		check(
			A.list.PulseBound.travel and A.list.PulseBound.shape == "launch",
			"Pulse Bound is the travel power"
		)
		check(A.list.HexBarrier.hex and A.list.HexBarrier.shape == "wall", "Hex Barrier is a wall of hexes")
		local seen = {}
		for _, id in A.order do
			local n = A.list[id].num
			check(not seen[n], "number " .. n .. " once")
			seen[n] = true
		end
	end)

	test("Energy path: one charge-up (Energy Lance), nothing gave one up, the cap is paths + 5", function()
		local n, mine = 0, 0
		local per = {}
		for _, row in A.list do
			if row.charge then
				n += 1
				per[row.set] = (per[row.set] or 0) + 1
				if row.set == "Energy" then
					mine += 1
				end
			end
		end
		check(n >= 22 and n <= #A.sets + 5, string.format("at most paths + 5 (%d)", n))
		check(mine == 1 and A.list.EnergyLance.charge ~= nil, "Energy's one charge-up power")
		for set, k in per do
			check(k <= 2, set .. " has 1 or 2 charge-ups")
		end
		check(A.list.RepelWave.charge ~= nil and A.list.CrescentWave.charge ~= nil, "the others keep theirs")
		check(ChargeRules.power(A.list.EnergyLance), "it charges as a power")
		local eff = AbilityRules.effective(Config, "EnergyLance", 1)
		local base = eff.coeff
		ChargeRules.apply(Config.Combat, eff, 1)
		check(eff.coeff > base, "a full charge hits harder")
	end)

	test("Energy path: Go Nova does crazy damage and wrecks the block", function()
		local sup = A.list.GoNova
		check(sup.slot == "super" and sup.shape == "field", "a field super")
		local total = sup.coeff * (sup.duration / sup.tick) + (sup.endCoeff or 0)
		local best = 0
		for _, id in ENERGY do
			if A.list[id].slot == "skill" then
				local e = AbilityRules.effective(Config, id, 1)
				local ticks = if e.tick and e.duration then e.duration / e.tick else 1
				local burst = if e.absorb then (e.burst or 1) * (1 + (e.absorbMax or 0)) else 0
				best = math.max(best, (e.coeff or 0) * ticks + (e.endCoeff or 0) + (e.landCoeff or 0) + burst)
			end
		end
		check(total > best * 2, string.format("out-damages any skill by far (%.1f vs %.1f)", total, best))
		check(
			BuildingState.abilityStruct(DS, sup) >= DS.superStruct * (DS.superStructMult or 1),
			"a super's destruction"
		)
		check(
			sup.structAtEnd and (sup.ringStruct or 0) > 0,
			"its rings break the street, the collapse the block"
		)
		check(sup.pvpCC ~= nil and sup.pvpCC <= 1, "a player is knocked only a short way")
		local base = AbilityRules.effective(Config, "GoNova", 5, 1)
		local cap = AbilityRules.effective(Config, "GoNova", 5, 1, { sup.cap })
		check((cap.endCoeff or 0) > (base.endCoeff or 0), "Hypernova's collapse hits harder")
		check(A.list.KineticSink.structDmg >= 1000, "the release breaks walls")
		check(A.list.PrimedPitch.structDmg >= 1000, "the primed blast breaks walls")
		check(
			A.list.PulseBound.structDmg > 0 and A.list.PulseBound.landCoeff > 0,
			"the landing cracks the street"
		)
	end)

	test("Energy path: EnergyRules (store, release, overcharge, pitch)", function()
		-- the store: only while open, capped at a full store
		local s = EnergyRules.open(1000, 0.5, 10)
		check(s.full == 500 and s.stored == 0, "a full store is half of max health")
		check(EnergyRules.store(s, 200, 1) and s.stored == 200, "a hit is kept")
		check(not EnergyRules.store(s, 0, 1), "nothing is nothing")
		check(EnergyRules.store(s, 900, 2) and s.stored == 500, "never past a full store")
		check(not EnergyRules.store(s, 50, 10), "a shut sink keeps nothing")
		check(not EnergyRules.store(nil, 50, 1), "no sink, no store")
		check(EnergyRules.share(s) == 1 and EnergyRules.share(nil) == 0, "how full")
		-- the release: 1 empty, 1 + absorbMax full, a little wider full
		local eff = { absorbMax = 1.5, radius = 14 }
		check(EnergyRules.releaseMult(eff, s) == 2.5, "a full store hits 2.5x")
		check(
			EnergyRules.releaseMult(eff, EnergyRules.open(1000, 0.5, 10)) == 1,
			"an empty one is a plain burst"
		)
		check(EnergyRules.releaseRadius(eff, s) == 17.5, "a full store a quarter wider")
		check(EnergyRules.storeBucket(0) == "empty" and EnergyRules.storeBucket(0.3) == "some", "buckets")
		check(EnergyRules.storeBucket(0.7) == "most" and EnergyRules.storeBucket(1) == "full", "buckets")
		-- overcharge: from its row, only while it lasts, the first `max` hits
		local o = EnergyRules.overcharge(A.list.BurnBright, 8)
		check(o.coeff == A.list.BurnBright.value and o.max == A.list.BurnBright.overMax, "from its row")
		check(EnergyRules.overcharged(o, 7.9) and not EnergyRules.overcharged(o, 8), "while it lasts")
		check(not EnergyRules.overcharged(nil, 0), "not without it")
		local hits = EnergyRules.overchargeHits({ { c = "a" }, { c = "b" }, { c = "c" } }, 2)
		check(#hits == 2 and hits[1] == "a" and hits[2] == "b", "the first max hits, in order")
		-- the pitch: harder with a real thing, plain with the plasma ball
		check(EnergyRules.pitchMult({ prime = 1.6 }, true) == 1.6, "a primed car blasts harder")
		check(EnergyRules.pitchMult({ prime = 1.6 }, false) == 1, "the plasma ball is plain")
		local x1, z1 = EnergyRules.clusterSpot(1, 4, 5)
		local x3, z3 = EnergyRules.clusterSpot(3, 4, 5)
		check(math.abs(x1) < 1e-6 and math.abs(z1 + 5) < 1e-6, "the first spark ahead")
		check(math.abs(x3) < 1e-6 and math.abs(z3 - 5) < 1e-6, "a ring round the blast")
		check(EnergyRules.releaseKind({ absorb = true }) == "sink", "kinds")
		check(
			EnergyRules.releaseKind({ prime = 1 }) == "pitch" and EnergyRules.releaseKind({}) == nil,
			"kinds"
		)
		-- the capstones grow it
		local sink = AbilityRules.effective(Config, "KineticSink", 4, 1)
		local over = AbilityRules.effective(Config, "KineticSink", 5, 1) -- the capstone comes at rank 5
		check(over.absorbMax > sink.absorbMax, "Overflow stores more")
		local bb = AbilityRules.effective(Config, "BurnBright", 5, 1, { A.list.BurnBright.cap })
		check(bb.overMax > A.list.BurnBright.overMax, "Critical Mass sets off more")
	end)

	test("Energy path: the server wiring (store, release, detonate, prime, PvP, analytics)", function()
		local hs = src("src/server/Services/HeroService.luau")
		check(
			string.find(hs, "EnergyRules.store(hero.kinetic, amount, now)", 1, true) ~= nil,
			"HeroService stores what was really taken (after mitigation and PvP compression)"
		)
		check(string.find(hs, '"EnergyStore"', 1, true) ~= nil, "the store shows on the player")
		local cs = src("src/server/Services/CombatService.luau")
		for _, needle in
			{
				"EnergyRules.open(hero.maxHealth",
				"EnergyRules.releaseMult(eff, store)",
				"EnergyRules.overcharge(eff,",
				"EnergyRules.overchargeHits(plan.hits, o.max)",
				"EnergyRules.pitchMult(eff, primed)",
				"EnergyRules.clusterSpot(k, eff.cluster",
				"CombatService.primeHook(hero, origin, land",
				'"energy_release"',
				"hexPart(",
			}
		do
			check(string.find(cs, needle, 1, true) ~= nil, "CombatService: " .. needle)
		end
		local ts = src("src/server/Services/ThrowService.luau")
		check(string.find(ts, "CombatService.primeHook = function", 1, true) ~= nil, "ThrowService primes")
		check(string.find(ts, '"EnergyPrimed"', 1, true) ~= nil, "the primed thing is tagged for devices")
		check(
			AnalyticsSchema.EVENTS.energy_release ~= nil and Config.Analytics.lowPriority.energy_release,
			"analytics, low priority"
		)
		-- PvP: every knock, stun or knockup on a player is capped
		for _, id in ENERGY do
			local row = A.list[id]
			if row.slot ~= "basic" and (row.status or row.knock or row.endStatus) then
				check(row.pvpCC ~= nil and row.pvpCC <= 1, id .. "'s hold on a player is short")
			end
		end
		check(A.list.KineticSink.absorbMax <= 1.5, "a full store hits at most 2.5x (Overflow 3.5x)")
		check(A.list.BurnBright.overMax <= 3, "a basic sets off only a few")
	end)

	test("Energy path: every move looks, moves, sounds and shows as its own", function()
		local M = Config.FxMoves
		local F = Config.Fx
		local cfx = src("src/client/Fx/CombatFx.luau")
		local afx = src("src/client/Fx/AbilityFx.luau")
		local flairs, hits, trails = {}, {}, {}
		for _, id in ENERGY do
			local r = M.moves[id]
			check(r ~= nil, id .. " has an effect recipe")
			if r then
				check(not flairs[r.flair] and not hits[r.hit], id .. " flair and hit are its own")
				flairs[r.flair], hits[r.hit] = true, true
				if r.trail then
					check(not trails[r.trail], id .. " trail is its own")
					trails[r.trail] = true
				end
			end
		end
		local p = F.paths.Energy
		check(
			p and p.piece == "hexcell" and p.mark == "kineticring" and p.super.look == "supernova",
			"the path look"
		)
		for _, other in { "Volt", "Pulse", "Light", "Sound", "Magnet", "Fire", "Reality", "Mind" } do
			local o = F.paths[other]
			if o then
				check(
					p.cast ~= o.cast and p.mark ~= o.mark and p.head ~= o.head and p.piece ~= o.piece,
					"not " .. other .. "'s look"
				)
			end
		end
		-- its colour stays well away from the pink and violet paths
		local mine = A.setColor.Energy
		for _, other in { "Reality", "Mind", "Sound", "Light", "Volt" } do
			local c = A.setColor[other]
			if c then
				local d = math.abs(c[1] - mine[1]) + math.abs(c[2] - mine[2]) + math.abs(c[3] - mine[3])
				check(d > 60, "its colour is not " .. other .. "'s (" .. d .. ")")
			end
		end
		check(F.lib.setElement.Energy == "kinetic" and F.lib.elements.kinetic ~= nil, "its own particles")
		check(F.lib.kinds.plasma ~= nil and F.lib.kinds.hexmote ~= nil, "plasma and hex motes")
		check(F.words.Energy and #F.words.Energy == 3, "Comic words")
		for _, name in { "plasmacore", "absorbfield", "primeglow", "lancecharge", "hexweave", "brightburn" } do
			check(table.find(FxPlan.CASTS, name) ~= nil, name .. " is a cast")
			check(
				string.find(cfx, "CAST." .. name .. " = function", 1, true) ~= nil,
				"CombatFx draws CAST." .. name
			)
		end
		for _, name in
			{ "SUPER.supernova", "MARK.kineticring", "HEAD.plasmaorb", "PIECE.hexcell", "DASH.pulsewake" }
		do
			check(string.find(cfx, name .. " = function", 1, true) ~= nil, "CombatFx draws " .. name)
		end
		for _, id in ENERGY do
			local r = M.moves[id]
			for _, name in { "HIT." .. r.hit, "FLAIR." .. r.flair } do
				check(string.find(afx, name .. " = function", 1, true) ~= nil, "AbilityFx draws " .. name)
			end
			if r.trail then
				check(
					string.find(afx, "TRAIL." .. r.trail .. " = function", 1, true) ~= nil,
					"draws its trail"
				)
			end
		end
		check(string.find(afx, "SCREEN.novaflash = function", 1, true) ~= nil, "the nova's flash")
		-- the path's own moments: capped per preset, shakes through the camera, hit-stop through CombatClient
		local efx = src("src/client/Fx/EnergyFx.luau")
		check(string.find(efx, "CameraController.shake(", 1, true) ~= nil, "shakes through the camera")
		check(string.find(efx, "QualityController.name", 1, true) ~= nil, "capped per preset")
		check(string.find(efx, "FxLib.pieces(", 1, true) ~= nil, "pieces through the effects budget")
		check(string.find(efx, "PLACEHOLDER ART", 1, true) ~= nil, "placeholder art is labelled")
		local EF = F.energy
		for _, k in { "outlines", "primed", "hexCells", "novaRings" } do
			local t = EF[k]
			check(t.low <= t.medium and t.medium <= t.high and t.high <= 6, k .. " stays few per preset")
		end
		check(EF.outlines.high + EF.primed.high <= 12, "Highlights stay well under Roblox's 31")
		check(has("src/client/Controllers/CombatClient.luau", "EnergyFx.result("), "hooked, with a hit-stop")
		check(has("src/client/init.client.luau", "EnergyFx.init()"), "started on the device")
		-- cast animations
		local seen = {}
		for _, id in ENERGY do
			local row = A.list[id]
			local clip = HeroAnim.castClip(row, nil, 1)
			check(HeroAnim.CLIPS[clip] ~= nil, id .. " plays " .. clip)
			if row.slot ~= "basic" then
				check(HeroAnim.ABILITY_CLIPS[id] ~= nil, id .. " has its own cast clip")
				check(not seen[clip], id .. " does not share " .. clip)
				seen[clip] = true
			end
		end
		check(HeroAnim.BASIC_CLIPS.Energy and #HeroAnim.BASIC_CLIPS.Energy == 2, "a left and right flick")
		check(HeroAnim.PATH_CLIPS.Energy ~= nil, "a fallback for new rows")
		-- icons: all eight on one sheet of their own, 20 or later (not uploaded yet: id 0 until nate's OK)
		local sheet = Config.Icons.ability.KineticBolt and Config.Icons.ability.KineticBolt[1]
		check(sheet ~= nil and sheet >= 20, "the Energy icons are on a new sheet")
		for _, id in ENERGY do
			local ic = Config.Icons.ability[id]
			check(ic ~= nil and ic[1] == sheet, id .. " is on the Energy sheet")
		end
		for id, ic in Config.Icons.ability do
			if ic[1] == sheet then
				check(A.list[id] and A.list[id].set == "Energy", id .. " shares the sheet only with Energy")
			end
		end
		check(
			sheet ~= nil and Config.Icons.sheets[sheet].file == "icons_" .. sheet .. ".png",
			"the sheet's file"
		)
	end)

	test("Energy path: every move has its own sound, capped (PLACEHOLDER SOUND)", function()
		local AU = Config.Audio
		for _, m in { "cast", "super", "hit", "charge" } do
			check(SoundPick.resolve(Config, AU.paths.Energy[m]) ~= nil, "Energy " .. m .. " sound plays")
		end
		local keys = {}
		for _, rows in AU.moves do
			for _, s in rows do
				local key = tostring(s.clip) .. "@" .. tostring(s.clipPitch)
				keys[key] = (keys[key] or 0) + 1
			end
		end
		for _, id in ENERGY do
			local rows = AU.moves[id]
			check(rows ~= nil, id .. " has its own sound rows")
			local row = A.list[id]
			local main = if row.slot == "super" then "super" else "cast"
			check(rows and rows[main] ~= nil, id .. " has its own " .. main)
			for moment, s in rows or {} do
				check(SoundPick.resolve(Config, s) ~= nil, id .. " " .. moment .. " plays")
				check(s.volume <= AU.moveCap, id .. " " .. moment .. " stays under the cap")
				local key = tostring(s.clip) .. "@" .. tostring(s.clipPitch)
				check(keys[key] == 1, id .. " " .. moment .. " is its own sound (" .. key .. ")")
			end
		end
		check(AU.moves.GoNova.done and AU.moves.GoNova.done.boom, "the collapse ducks the music")
		check(
			has("src/client/Fx/EnergyFx.luau", 'Juice.move(row.id, "done"'),
			"the release and the collapse play"
		)
	end)

	test("Energy path: phones fit nine Elemental tabs, never under the tap minimum", function()
		local n = #AbilityRules.paths(Config, "Elemental")
		check(n >= 9, "nine Elemental paths")
		local ls = src("src/client/Ui/LoadoutScreen.luau")
		check(
			string.find(ls, "local twoRows = compact and n > 5", 1, true) ~= nil,
			"more than five take two rows"
		)
		check(string.find(ls, "rows = 3", 1, true) ~= nil, "and a third row when two would be too narrow")
		-- the smallest phone (iPhone SE, 667 wide): nine tabs in two rows of five stay over the tap minimum
		local tabsW = 667 * 0.94 - 20
		check((tabsW / math.ceil(n / 2)) - 6 >= Config.Ui.phone.minTap, "each tab stays tap-sized")
		check(#string.upper(A.setName.Energy) <= 12, "the tab's name fits")
	end)
end
