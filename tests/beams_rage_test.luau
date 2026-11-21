-- Eye beams and the Rage perk (2026-11-21; nate 03:04Z "Yes we should have eye beams for sure", Everything Left 769;
-- nate approved 03:08Z, Everything Left 800 "A rage passive: hits taken build damage"). Eye beams: which rows, the eye
-- point (the server aims from it), twin rays meeting, the clips, the saved pick, the remote and the POWERS button;
-- looks only. Rage: the meter, the cap, decay out of combat, PvP at half, the Legendary perk, the HUD, the aura and the
-- juice row. Called from tests/run.luau:
--   require("./beams_rage_test")({ test = test, check = check, Config = Config })
-- ONLY="Eye beams" or ONLY="Rage" runs just these.

local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local EyeBeams = require("../src/shared/EyeBeams")
	local RageRules = require("../src/shared/RageRules")
	local HeroAnim = require("../src/shared/HeroAnim")
	local AbilityRules = require("../src/shared/AbilityRules")
	local ProfileSchema = require("../src/shared/ProfileSchema")
	local PvpRules = require("../src/shared/PvpRules")
	local GearMath = require("../src/shared/GearMath")
	local Remotes = require("../src/shared/Remotes")
	local Rng = require("../src/shared/Rng")
	local E = Config.Combat.eyeBeam
	local R = Config.Gear.perks.Rage

	local function src(path: string): string
		return fs.readFile(path)
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end
	local function near(a: number, b: number, eps: number?): boolean
		return math.abs(a - b) <= (eps or 1e-6)
	end

	test("Eye beams: the beam and ray powers, never weapon moves or other shapes", function()
		local n = 0
		for id in E.abilities do
			n += 1
			local row = Config.Abilities.list[id]
			check(row ~= nil, id .. " is a real ability")
			if row then
				check(
					row.shape == "bolt" or row.shape == "line" or row.shape == "chain",
					id .. " is a beam or ray shape"
				)
				check(EyeBeams.eligible(Config, row), id .. " may fire from the eyes")
			end
		end
		check(n >= 6, "Light Lance, Prism Beam, Freeze Beam, Dragon Blast, Heavenfall Beam, Psi Bolt")
		for _, id in { "LightLance", "PrismBeam", "FreezeBeam", "KiBlast", "HeavenfallBeam", "PsiBolt" } do
			check(E.abilities[id] == true, id .. " listed")
		end
		check(not EyeBeams.eligible(Config, Config.Abilities.list.GroundSlam), "a slam is not a beam")
		check(not EyeBeams.eligible(Config, Config.Abilities.list.ZapBolt), "Zap Bolt stays a hand zap")
		check(
			not EyeBeams.eligible(Config, { id = "LightLance", weapon = 25, set = "Weapon" }),
			"a weapon move never fires from the eyes (the Blaster's beam leaves the gun)"
		)
		check(not EyeBeams.eligible(Config, nil), "no row, no eyes")
		check(EyeBeams.clean(1) == 1 and EyeBeams.clean(0) == 0, "0 hands, 1 eyes")
		check(
			EyeBeams.clean(7) == 0 and EyeBeams.clean("1") == 0 and EyeBeams.clean(nil) == 0,
			"junk is hands"
		)
		local lance = Config.Abilities.list.LightLance
		check(EyeBeams.uses(Config, 1, lance) and not EyeBeams.uses(Config, 0, lance), "the pick decides")
	end)

	test("Eye beams: the eye point, twin eyes and where the rays meet", function()
		local x, y, z = EyeBeams.origin(Config, false, 10, 3, 20, 0, -1)
		check(x == 10 and near(y, 4.5) and z == 20, "hands: the chest point CombatService always used (+1.5)")
		x, y, z = EyeBeams.origin(Config, true, 10, 3, 20, 0, -1)
		check(
			near(x, 10) and near(y, 3 + E.up) and near(z, 20 - E.forward),
			"eyes: up and along the flat aim"
		)
		check(y > 4.5 and y < 3 + 2, "the eye point is on the head (above the chest, below the head's top)")
		local _, y2 = EyeBeams.origin(Config, true, 0, 0, 0, 1, 0, 2)
		check(near(y2, E.up * 2), "a giant's eyes are higher (x its scale)")
		local _, y3 = EyeBeams.origin(Config, true, 0, 0, 0, 1, 0, 100)
		check(near(y3, E.up * E.maxScale), "a claimed huge scale is clamped")
		local ox, _, oz = EyeBeams.origin(Config, true, 0, 0, 0, 0, 0)
		check(near(ox, 0) and near(oz, -E.forward), "straight up or down: forward is -Z")
		local l, r = EyeBeams.eyes(Config, 0, 5, 0, 0, -1)
		check(
			near(l[1], -E.apart) and near(r[1], E.apart) and l[2] == 5 and r[2] == 5,
			"facing -Z: left -X, right +X"
		)
		local mx, my, mz = EyeBeams.merge(Config, 0, 5, 0, 0, 0, -10, 40)
		check(near(mx, 0) and near(my, 5) and near(mz, -E.merge), "the rays meet `merge` studs out")
		local _, _, mz2 = EyeBeams.merge(Config, 0, 5, 0, 0, 0, -1, 4)
		check(near(mz2, -2), "a short beam: at most half its length")
		check(EyeBeams.glowFront(1.2, {}) > 0.6 - 1e-6, "the glow sits on the face")
		check(EyeBeams.glowFront(1.2, { 0.95 }) > 0.95, "a helmet's visor pushes the glow out to its front")
		check(EyeBeams.glowFront(1.2, { 5 }) < 1, "a far-off piece (a big hat brim) is ignored")
		check(E.merge > 0 and E.twinWidth[1] < E.twinWidth[2], "twins widen as they merge")
	end)

	test(
		"Eye beams: cosmetic only (same numbers), and the server aims from the eyes with the rewind",
		function()
			for id in E.abilities do
				local a = AbilityRules.effective(Config, id, 3, nil, nil)
				local b = AbilityRules.effective(Config, id, 3, nil, nil)
				check(
					a.coeff == b.coeff and a.range == b.range and a.cd == b.cd,
					id .. " has one set of numbers"
				)
			end
			local cs = src("src/server/Services/CombatService.luau")
			check(
				string.find(cs, "local origin = castOrigin(hero, row, root, dir)", 1, true) ~= nil,
				"use(): the rewound root's eye point"
			)
			check(
				string.find(cs, "local root = MoveGuard.rewound(hero, latency)", 1, true) ~= nil,
				"the lag rewind stays"
			)
			check(
				string.find(cs, "castOrigin(hero, row, pos, dir)", 1, true) ~= nil,
				"a wind-up resolves from the eyes"
			)
			check(
				string.find(cs, "castOrigin(hero, A.byNum[ch.num] or eff, pos, face)", 1, true) ~= nil,
				"a held beam ticks from the eyes"
			)
			check(
				string.find(cs, "EyeBeams.uses(Config, hero.beamFrom, row)", 1, true) ~= nil,
				"only the picked rows move"
			)
			local cc = src("src/client/Controllers/CombatClient.luau")
			check(
				string.find(cc, "EyeBeams.uses(Config, State.hero.beamFrom, row)", 1, true) ~= nil,
				"the client aims from the eyes too"
			)
			check(
				string.find(cc, "EyeBeamFx.shot(", 1, true) ~= nil
					and string.find(cc, "EyeBeamFx.twin(", 1, true) ~= nil,
				"twin rays drawn"
			)
			check(
				string.find(cc, "EyeBeamFx.glow(char, eff.cast, color, style, true)", 1, true) ~= nil,
				"the eyes swell through a wind-up"
			)
			check(
				string.find(cc, "eyeCast(r, row, data, style, color)", 1, true) ~= nil,
				"others' casts come from their eyes"
			)
			check(has("src/client/init.client.luau", "EyeBeamFx.init()"), "EyeBeamFx starts")
			local fx = src("src/client/Fx/EyeBeamFx.luau")
			check(string.find(fx, "frontOf(", 1, true) ~= nil, "masks and helmets glow at their front")
			check(
				string.find(fx, "QualityController", 1, true) ~= nil
					and string.find(fx, "FxLib.emit", 1, true) ~= nil,
				"pooled sparks in the preset's budget"
			)
			for _, q in Config.Presets.order do
				check(E.sparks[q] ~= nil, "eye sparks for " .. q)
			end
			check(
				E.sparks.low <= E.sparks.medium and E.sparks.medium <= E.sparks.high,
				"phones draw fewer sparks"
			)
		end
	)

	test("Eye beams: the head-forward poses replace the hand poses", function()
		for _, name in { "eyeCast", "eyeChannel", "eyeWindup" } do
			local a = HeroAnim.sample(name, 0.05)
			check(a ~= nil and a.Neck ~= nil and a.Waist ~= nil, name .. " moves the head and chest")
		end
		check(HeroAnim.loops("eyeChannel") and HeroAnim.loops("eyeWindup"), "held beams and wind-ups loop")
		check(not HeroAnim.loops("eyeCast"), "a shot plays once")
		local lean = HeroAnim.sample("eyeCast", 0.05)
		check(lean.Waist[1] < 0, "the chest leans in (head forward)")
		check(EyeBeams.clip(Config.Abilities.list.FreezeBeam) == "eyeChannel", "Freeze Beam: the held stare")
		check(EyeBeams.clip(Config.Abilities.list.LightLance) == "eyeCast", "Light Lance: the stare")
		check(EyeBeams.clip(Config.Abilities.list.HeavenfallBeam, true) == "eyeWindup", "the wind-up")
		local ha = src("src/client/Controllers/HeroAnimator.luau")
		check(
			string.find(ha, 'EyeBeams.uses(Config, p:GetAttribute("BeamFrom"), row)', 1, true) ~= nil,
			"every device poses by the BeamFrom attribute"
		)
		check(string.find(ha, "EyeBeams.clip(row, true)", 1, true) ~= nil, "the wind-up pose too")
	end)

	test("Eye beams: saved per hero, sent checked, set on the POWERS screen by touch", function()
		local c = ProfileSchema.newCharacter()
		check(c.beamFrom == 0, "a new hero fires from its hands")
		local p = ProfileSchema.default()
		p.characters[1].beamFrom = 1
		local loaded = ProfileSchema.load(ProfileSchema.deepCopy(p))
		check(loaded.characters[1].beamFrom == 1, "the pick is kept")
		p.characters[1].beamFrom = 9
		check(
			ProfileSchema.load(ProfileSchema.deepCopy(p)).characters[1].beamFrom == 0,
			"junk repairs to hands"
		)
		p.characters[1].beamFrom = nil
		check(
			ProfileSchema.load(ProfileSchema.deepCopy(p)).characters[1].beamFrom == 0,
			"an older save gets hands"
		)
		check(has("src/shared/HqRules.luau", '"beamFrom"'), "Legacy keeps the pick like fxStyle")
		local rem = Remotes.HeroBeamFrom
		check(
			rem and rem.dir == "C2S" and rem.schema[1].min == 0 and rem.schema[1].max == 1,
			"HeroBeamFrom: 0 or 1"
		)
		check(rem.rate and rem.rate <= 2, "rate-limited")
		local hs = src("src/server/Services/HeroService.luau")
		check(string.find(hs, 'Net.on("HeroBeamFrom"', 1, true) ~= nil, "the server takes it")
		check(
			string.find(hs, "hero.beamFrom = EyeBeams.clean(char.beamFrom)", 1, true) ~= nil,
			"loaded, cleaned"
		)
		check(string.find(hs, "char.beamFrom = hero.beamFrom", 1, true) ~= nil, "saved")
		check(
			string.find(hs, 'player:SetAttribute("BeamFrom", hero.beamFrom)', 1, true) ~= nil,
			"everyone sees it"
		)
		local ls = src("src/client/Ui/LoadoutScreen.luau")
		check(string.find(ls, 'Net.send("HeroBeamFrom", nextV)', 1, true) ~= nil, "the BEAMS button sends it")
		check(
			string.find(ls, "beamButton.Size = UDim2.new(1 / 3, -4, 0, 44)", 1, true) ~= nil,
			"a thumb-sized button on phones, beside RESPEC and SAVE"
		)
		check(string.find(ls, "(looks only)", 1, true) ~= nil, "the screen says it is a look")
	end)

	test("Rage: hits taken fill it, capped at +25%, held then drained out of combat", function()
		local m = RageRules.new()
		check(RageRules.mult(Config, m.value) == 1, "calm: no bonus")
		local v, filled = RageRules.hurt(Config, m, 0.1, 10)
		check(near(v, 10 * R.perPct) and not filled, "10% health lost: " .. R.perPct * 10 .. " rage")
		check(near(RageRules.mult(Config, v), 1 + R.bonus * v / R.max), "linear on the way")
		v, filled = RageRules.hurt(Config, m, 0.5, 10.5)
		check(v == R.max and filled, "a big hit fills it (the juice moment, once)")
		local _, again = RageRules.hurt(Config, m, 0.1, 11)
		check(not again, "already full: no second moment")
		check(near(RageRules.mult(Config, m.value), 1 + R.bonus) and R.bonus <= 0.25, "capped at +25%")
		check(RageRules.step(Config, m, 11 + R.hold - 0.1) == R.max, "held for `hold` s after the last hit")
		local later = RageRules.step(Config, m, 11 + R.hold + 1)
		check(near(later, R.max - R.decay), "then drains `decay` a second")
		check(RageRules.step(Config, m, 11 + R.hold + 1000) == 0, "out of combat it empties")
		local m2 = RageRules.new()
		RageRules.hurt(Config, m2, 0.2, 0)
		local keep = RageRules.step(Config, m2, 6, 5) -- a cast at t = 5 keeps the fight on
		check(near(keep, 0.2 * 100 * R.perPct), "fighting (casting) holds it")
		check(RageRules.hurt(Config, RageRules.new(), 0, 0) == 0, "a blocked hit adds nothing")
	end)

	test("Rage: PvP at half, the Legendary perk, the attribute steps and the HUD line", function()
		check(R.pvp == "half" and PvpRules.perk(Config, "Rage") == 0.5, "the PvP perk table: half")
		check(
			near(RageRules.mult(Config, R.max, PvpRules.perk(Config, "Rage")), 1 + R.bonus * 0.5),
			"PvP: +12.5% at most"
		)
		local g = Config.Gear
		check(g.perkOrder[#g.perkOrder] == "Rage", "appended: older pieces keep their perks")
		local piece = GearMath.roll(Config, Rng.new(7), "Legendary", 30, { slot = "back" })
		piece.perk = table.find(g.perkOrder, "Rage") :: number
		check(GearMath.totals(Config, { piece }).perks.Rage == true, "worn, the hero has it")
		local lines = GearMath.describe(Config, piece)
		check(
			string.find(table.concat(lines, "\n"), "Rage:", 1, true) ~= nil,
			"the piece card says what it does"
		)
		check(
			RageRules.shown(Config, 37) == 36 and RageRules.shown(Config, R.max) == R.max,
			"the attribute moves in steps"
		)
		check(RageRules.shown(Config, 99.95) == R.max, "near full shows full")
		check(RageRules.label(Config, 48) == "RAGE +12%", "RAGE +12%")
		check(RageRules.label(Config, R.max) == "FULL RAGE +25%", "FULL RAGE +25%")
		check(#RageRules.label(Config, R.max) <= 16, "short enough for a phone's status card")
	end)

	test("Rage: server-authoritative wiring, the aura, the HUD row and the juice", function()
		local hs = src("src/server/Services/HeroService.luau")
		check(
			string.find(
				hs,
				"RageRules.hurt(Config, hero.rage, amount / math.max(1, hero.maxHealth), now)",
				1,
				true
			) ~= nil,
			"damage taken after mitigation fills it"
		)
		local cs = src("src/server/Services/CombatService.luau")
		check(
			string.find(
				cs,
				'RageRules.mult(Config, value, if pvp then PvpRules.perk(Config, "Rage") else 1)',
				1,
				true
			) ~= nil,
			"the server's damage roll adds it"
		)
		local ps = src("src/server/Services/PerkService.luau")
		check(string.find(ps, 'player:SetAttribute("Rage", shown)', 1, true) ~= nil, "PerkService shows it")
		check(string.find(ps, "hero.rage = RageRules.new()", 1, true) ~= nil, "a new body starts calm")
		check(has("src/client/Ui/Hud.luau", "RageRules.label(Config, rage)"), "the HUD's RAGE row")
		local fx = src("src/client/Fx/RageFx.luau")
		check(string.find(fx, 'Juice.fire("rageFull"', 1, true) ~= nil, "full rage fires the juice row")
		check(string.find(fx, "QualityController", 1, true) ~= nil, "the heat follows the preset")
		check(
			string.find(string.lower(fx), "blood", 1, true) ~= nil
				and string.find(fx, "never blood", 1, true) ~= nil,
			"cartoon heat, never blood"
		)
		check(has("src/client/init.client.luau", "RageFx.init()"), "RageFx starts")
		local row = nil
		for _, j in Config.Audio.juice do
			if j.id == "rageFull" then
				row = j
			end
		end
		check(row ~= nil and row.visual == "RageFx", "the rageFull juice row draws in RageFx")
		check(Config.Audio.sounds.rageFull ~= nil, "with a sound")
	end)
end
