-- The seventeenth polish pass (2026-11-26): Awakening, forms, team-up combos and supers as one state machine. Pass
-- 16's leftover first (a respawn while Awakened showed no form on the new body), then the meter's gains and losses
-- (Downed, defeat, a slot switch), the forms' size (camera, cut-in, PvP hit size, a new body), the combos (phases,
-- PvP) and the supers (the Awakened ring, wind-ups cut by a Downed or a server move, the device's sweep). One test per
-- fix: the rules run as plain data, the rest read the code path that was fixed (the Studio checks are
-- notes/Tasks.md 2320-2349). The list is notes/Polish Pass.md ("Seventeenth pass"). Called from tests/run.luau:
--   require("./polish_pass17_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 17" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local Awakening = require("../src/shared/Awakening")
	local AbilityRules = require("../src/shared/AbilityRules")
	local ShiftRules = require("../src/shared/ShiftRules")
	local CinemaPlan = require("../src/shared/CinemaPlan")
	local AW = Config.Abilities.awakening

	local cache: { [string]: string } = {}
	local function src(path: string): string
		if not cache[path] then
			cache[path] = fs.readFile(path)
		end
		return cache[path]
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end
	local function body(path: string, header: string): string
		local text = src(path)
		local a = string.find(text, header, 1, true)
		if not a then
			return ""
		end
		local b = string.find(text, "\nend\n", a, true) or #text
		return string.sub(text, a, b)
	end
	local function within(text: string, needle: string): boolean
		return string.find(text, needle, 1, true) ~= nil
	end
	local SV = "src/server/Services/"
	local CS = SV .. "CombatService.luau"
	local HS = SV .. "HeroService.luau"
	local CC = "src/client/Controllers/CombatClient.luau"
	local AURA = "src/client/Fx/AuraFx.luau"

	---------------------------------------------------------------------------
	-- Pass 16's leftover: the form on a new body
	---------------------------------------------------------------------------

	test("Polish pass 17 #1: Awakened on a new body or a rebuilt look: the form comes back", function()
		local up = body(AURA, "local function update(")
		check(within(up, 'not rig.char:FindFirstChild("FormLook")'), "a body with no FormLook while Awakened")
		check(within(up, "AuraFx.form(rig.char, want,"), "the form put back at the tier it had reached")
		check(within(up, ", false)"), "silently (no second voice cue)")
		check(has(AURA, "formWant[p] = t"), "each step records the tier reached")
	end)

	test(
		"Polish pass 17 #2: a hero already Awakened when this device first sees them shows the form",
		function()
			local init = body(AURA, "function AuraFx.init()")
			local a = string.find(init, "local function watch(p: Player)", 1, true) :: number
			local seg = string.sub(init, a, a + 400)
			check(within(seg, 'if p:GetAttribute("Awakened") == true then'), "checked as the watch starts")
			check(within(seg, 'formWant[p] = AuraFx.formTier(p:GetAttribute("Level"))'), "at the hero's cap")
		end
	)

	test("Polish pass 17 #3: an earlier Awakening's late form steps never land on the next", function()
		local init = body(AURA, "function AuraFx.init()")
		check(within(init, "formToken[p] = (formToken[p] or 0) + 1"), "a token per Awakened change")
		check(within(init, "formToken[p] == token"), "a step lands only on its own Awakening")
		check(within(init, "formWant[p] = nil"), "the end forgets the tier")
	end)

	---------------------------------------------------------------------------
	-- The meter: gains and losses
	---------------------------------------------------------------------------

	test(
		"Polish pass 17 #4: Downed or defeated ends an Awakening (the meter's spend is kept spent)",
		function()
			local m = Awakening.new()
			m.value = AW.max
			check(Awakening.start(Config, m, 100), "starts")
			check(Awakening.active(m, 101), "on")
			check(Awakening.stop(m, 102) == true, "stop says it was running")
			check(not Awakening.active(m, 102.1), "off at once")
			check(m.value == 0, "the meter stays spent")
			check(Awakening.stop(m, 103) == false, "a second stop: nothing was running")
			check(Awakening.damageMult(Config, m, 102.5, false) == 1, "no more damage bonus")
			local down = body(CS, "function CombatService.heroDown(")
			check(
				within(down, "HeroService.endAwakening(hero)"),
				"heroDown (Downed, PvP defeat, a plain Reset)"
			)
			check(
				within(body(HS, "function HeroService.endAwakening("), "HeroService.sendStatus(hero)"),
				"sent"
			)
			check(
				has(HS, "HeroService.endAwakening(hero) -- (polish pass 17) a defeat ends"),
				"bots' defeat too"
			)
		end
	)

	test(
		"Polish pass 17 #5: a slot switch or a Legacy retire: no Awakening, meter or form carried over",
		function()
			local a = body(HS, "local function applyProfileInner(")
			check(within(a, "if hero.loaded then"), "only on a reload (the first load has nothing to carry)")
			check(within(a, "HeroService.endAwakening(hero)"), "the Awakening ends")
			check(within(a, "hero.meter.value = 0"), "the meter empties")
			check(within(a, "HeroService.endForm(hero)"), "the form ends")
		end
	)

	test("Polish pass 17 #6: an overkill blow fills the meter only by the health it took", function()
		check(Awakening.hurtShare(10000, 50, 100) == 0.5, "a huge hit on half health: half")
		check(Awakening.hurtShare(10, 100, 100) == 0.1, "a plain hit as before")
		check(Awakening.hurtShare(10, 0, 100) == 0, "nothing left: nothing")
		local m = Awakening.new()
		Awakening.hurt(Config, m, Awakening.hurtShare(1e6, 5, 100), 0)
		check(m.value < AW.max, "a one-shot at 5% health no longer fills the meter (" .. m.value .. ")")
		check(
			has(
				HS,
				"Awakening.hurt(Config, hero.meter, Awakening.hurtShare(amount, hero.health, hero.maxHealth), now)"
			),
			"HeroService.damage uses it"
		)
	end)

	test("Polish pass 17 #7: no Awakening while Downed, on a fast-travel flight or in the creator", function()
		local aw = body(HS, "function HeroService.awaken(")
		for _, needle in { "not hero.alive", "hero.downed", "hero.traveling", 'hero.scene == "creator"' } do
			check(within(aw, needle), "refused: " .. needle)
		end
	end)

	test("Polish pass 17 #8: Awakening speeds the skill cooldowns already running", function()
		local rate, dur = AW.cooldownRate, AW.duration
		local cut = Awakening.cooldownCut(Config, 10)
		check(math.abs(cut - (10 - 10 / rate)) < 1e-6, "one due inside it comes in at the faster rate")
		local span = dur * rate
		check(
			math.abs(Awakening.cooldownCut(Config, span + 30) - dur * (rate - 1)) < 1e-6,
			"a long one: the most"
		)
		check(Awakening.cooldownCut(Config, 0) == 0, "a ready one: nothing")
		check(
			math.abs(Awakening.cooldownCut(Config, span) - dur * (rate - 1)) < 1e-6,
			"the two meet at the edge"
		)
		local aw = body(HS, "function HeroService.awaken(")
		check(
			within(aw, 'row.slot ~= "super" and row.slot ~= "basic"'),
			"skills only (supers keep superCharge)"
		)
		check(within(aw, 'Net.fire("CooldownCut", hero.player, row.num, cut)'), "the device's sweep follows")
	end)

	---------------------------------------------------------------------------
	-- Supers
	---------------------------------------------------------------------------

	test("Polish pass 17 #9: the Awakened super's ring is drawn at the size that hits", function()
		local eff = { coeff = 4, endCoeff = 2, radius = 20 }
		Awakening.boostSuper(Config, eff, AbilityRules.SCALED)
		check(math.abs(eff.coeff - 4 * (1 + AW.superCoeff)) < 1e-6, "coeff")
		check(math.abs(eff.endCoeff - 2 * (1 + AW.superCoeff)) < 1e-6, "every scaled number")
		check(math.abs(eff.radius - 20 * AW.superRadius) < 1e-6, "radius x superRadius")
		check(eff.awakenedSuper == true, "marked")
		check(AW.superRadius == 1.15, "the same 15% as before")
		check(has(CS, "Awakening.boostSuper(Config, eff, AbilityRules.SCALED)"), "the server")
		local n = 0
		for _ in string.gmatch(src(CC), "Awakening%.boostSuper%(Config, eff, AbilityRules%.SCALED%)") do
			n += 1
		end
		check(n == 2, "the device's cast and its held aim (" .. n .. ")")
	end)

	test(
		"Polish pass 17 #10: every wind-up is kept, so Downed, a Reset or a server move cancels it",
		function()
			check(
				has(CS, "light = not GuardMath.heavyWindup(Config.Guard, eff),"),
				"a light wind-up kept, marked"
			)
			local BS = src(SV .. "BlockService.luau")
			local n = 0
			for _ in string.gmatch(BS, "w and not w%.light and not w%.cancelled") do
				n += 1
			end
			check(n == 2, "only a heavy one is interrupted by a hit (" .. n .. ")")
			check(
				within(body(CS, "function CombatService.serverMoved("), "hero.windup.cancelled = true"),
				"a server move"
			)
		end
	)

	test(
		"Polish pass 17 #11: a wind-up cut by a Downed costs the interrupt's share of its cooldown",
		function()
			local down = body(CS, "function CombatService.heroDown(")
			check(within(down, "GuardMath.refund(Config.Guard, w.full)"), "the interrupt's refund")
			check(within(down, 'Net.fire("CooldownCut", hero.player, w.num, left - keep)'), "the device told")
			check(within(down, "hero.windup.cancelled = true"), "still cancelled")
		end
	)

	test(
		"Polish pass 17 #12: an Awakened super sent before the device knew: the sweep runs the halved cooldown",
		function()
			check(has(CC, "local function awakenedSuperCd(row: any)"), "the sync")
			check(within(body(CC, "local function awakenedSuperCd("), "awakened = true"), "the Awakened sum")
			check(
				has(CC, 'if mine and kind == K.CAST and r.aw == 1 and row.slot == "super" then'),
				"on your CAST"
			)
			check(has(CS, "r.aw = 1"), "the server marks it")
		end
	)

	test("Polish pass 17 #13: Awaken is not sent while Downed or under a mission camera beat", function()
		local init = body(CC, "function CombatClient.init()")
		local a = string.find(init, 'elseif action == "Awaken" then', 1, true) :: number
		local seg = string.sub(init, a, a + 500)
		check(within(seg, "PvpClient.downed()"), "Downed")
		check(within(seg, 'sc.owner == "mission" and sc.beat == true and not sc.free'), "a mission beat")
	end)

	test("Polish pass 17 #14: the AWAKEN button hides while Downed", function()
		check(
			has("src/client/Ui/Hud.luau", 'not awake and player:GetAttribute("Downed") ~= true'),
			"the button's rule"
		)
	end)

	---------------------------------------------------------------------------
	-- Forms
	---------------------------------------------------------------------------

	test("Polish pass 17 #15: a scaled form's PvP hit size follows its drawn body", function()
		check(ShiftRules.bodyRadius(2.5, nil) == 2.5, "plain")
		check(ShiftRules.bodyRadius(2.5, 4) == 10, "Titan Form")
		check(ShiftRules.bodyRadius(2.5, 0.4) == 1, "Shrink")
		check(ShiftRules.bodyRadius(2.5, 50) == 10, "clamped high")
		check(has(SV .. "FlagService.luau", "r = ShiftRules.bodyRadius(2.5, h.formScale)"), "PvP targets")
		check(
			has(CS, "r = ShiftRules.bodyRadius(2.5, h.formScale),\n\t\t\t\thero = h,"),
			"a channel's or riposte's target"
		)
		local forms = 0
		for _, row in Config.Abilities.list do
			if row.form and row.scale then
				forms += 1
				local r = ShiftRules.bodyRadius(2.5, row.scale)
				check(r > 0.5 and r <= 10, row.id .. " in range")
			end
		end
		check(forms >= 6, "the scaled forms (" .. forms .. ")")
	end)

	test("Polish pass 17 #16: the camera zooms with a scaled form's body and back", function()
		local lo, hi = CinemaPlan.formZoom(Config, 1)
		check(lo == 6 and hi == 60, "plain: Roblox's 6 to 60")
		lo, hi = CinemaPlan.formZoom(Config, 0.4)
		check(lo == 6 and hi == 60, "tiny: plain")
		lo, hi = CinemaPlan.formZoom(Config, 4)
		check(lo == 24 and hi == 64, "Titan Form: 24 to 64 (" .. lo .. ", " .. hi .. ")")
		lo, hi = CinemaPlan.formZoom(Config, 10)
		check(lo == 30 and hi >= lo + 40, "capped")
		check(
			has("src/client/Controllers/CameraController.luau", "CinemaPlan.formZoom(Config, s)"),
			"the device"
		)
	end)

	test("Polish pass 17 #17: the super cut-in's close shot grows with the body", function()
		local C = Config.Cinema.camera.cutIn
		local d, s, h = CinemaPlan.cutInShot(Config, 1)
		check(d == C.dist and s == C.side and h == C.height, "plain")
		d, s, h = CinemaPlan.cutInShot(Config, 4)
		check(d == C.dist * 4 and h == C.height * 4 and s == C.side * 4, "Titan Form")
		d = CinemaPlan.cutInShot(Config, 0.4)
		check(d == C.dist, "tiny keeps the plain shot")
		check(
			has(
				"src/client/Controllers/CameraController.luau",
				"CinemaPlan.cutInShot(Config, bodyScale(char))"
			),
			"the device"
		)
	end)

	test("Polish pass 17 #18: a giant's outline follows a new body", function()
		check(
			has("src/client/Fx/FormFx.luau", "g.form ~= form or g.char ~= p.Character"),
			"restarted on a new body"
		)
	end)

	---------------------------------------------------------------------------
	-- Team-up combos
	---------------------------------------------------------------------------

	local function use(hero: number, set: string, t: number, key: number?): any
		return { hero = hero, set = set, x = 0, y = 0, z = 0, t = t, key = key }
	end

	test("Polish pass 17 #19: two heroes in different phases never pair", function()
		local book = Awakening.comboBook()
		check(Awakening.noteSuper(Config, book, use(1, "Frost", 0, 7)) == nil, "the first")
		check(Awakening.noteSuper(Config, book, use(2, "Volt", 1, nil)) == nil, "the open world's: no pair")
		local book2 = Awakening.comboBook()
		Awakening.noteSuper(Config, book2, use(1, "Frost", 0, 7))
		local p = Awakening.noteSuper(Config, book2, use(2, "Volt", 1, 7))
		check(p ~= nil and p.id == "Storm", "the same run: Storm")
		local book3 = Awakening.comboBook()
		Awakening.noteSuper(Config, book3, use(1, "Frost", 0))
		check(Awakening.noteSuper(Config, book3, use(2, "Volt", 1)) ~= nil, "the open world pairs as before")
		check(has(CS, "key = EnemyService.soloKey(hero),"), "the server sends the phase")
	end)

	test(
		"Polish pass 17 #20: two to four heroes: each super pairs once, the window and reach hold",
		function()
			local cfg = Config.Abilities.combos
			local book = Awakening.comboBook()
			Awakening.noteSuper(Config, book, use(1, "Frost", 0))
			local p = Awakening.noteSuper(Config, book, use(2, "Volt", 1))
			check(p ~= nil, "two: a pair")
			check(
				Awakening.noteSuper(Config, book, use(3, "Titan", 1.5)) == nil,
				"a third: both already paired"
			)
			local p2 = Awakening.noteSuper(Config, book, use(4, "Frost", 2))
			check(p2 ~= nil and p2.id == "GlacierThrow", "a fourth pairs with the third")
			local late = Awakening.comboBook()
			Awakening.noteSuper(Config, late, use(1, "Frost", 0))
			check(
				Awakening.noteSuper(Config, late, use(2, "Volt", cfg.window + 0.1)) == nil,
				"past the window"
			)
			local far = Awakening.comboBook()
			Awakening.noteSuper(Config, far, use(1, "Frost", 0))
			local u = use(2, "Volt", 1)
			u.x = cfg.distance + 1
			check(Awakening.noteSuper(Config, far, u) == nil, "past the reach")
		end
	)

	test(
		"Polish pass 17 #21: a combo on a flagged player caught in it counts as a super (PvP's 60%)",
		function()
			check(has(CS, "slow = pair.slow,\n\t\tcombo = true,"), "the combo is marked")
			check(
				has(
					CS,
					'FlagService.damage(hero, target, dmg, eff.slot == "super" or eff.combo == true, eff)'
				),
				"60%"
			)
		end
	)
end
