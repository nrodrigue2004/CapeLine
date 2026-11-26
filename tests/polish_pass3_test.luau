-- The third polish pass (2026-11-23; nate: "it lacks so much polish"): the power fantasy. One test per rough edge
-- fixed in the powers, weapons, combos, mobility, Awakening and destruction from powers, plus a headless sweep of
-- every ability and weapon move. The list is notes/Polish Pass.md ("Third pass"). Called from tests/run.luau:
--   require("./polish_pass3_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 3" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local CastPlan = require("../src/shared/CastPlan")
	local AbilityRules = require("../src/shared/AbilityRules")
	local HitQuery = require("../src/shared/HitQuery")
	local BuildingState = require("../src/shared/BuildingState")
	local Remotes = require("../src/shared/Remotes")
	local A = Config.Abilities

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
	-- the text of one function (from its header to the next top-level `end`)
	local function body(path: string, header: string): string
		local text = src(path)
		local a = string.find(text, header, 1, true)
		if not a then
			return ""
		end
		local b = string.find(text, "\nend\n", a, true) or #text
		return string.sub(text, a, b)
	end
	local SV = "src/server/Services/"
	local CS = SV .. "CombatService.luau"
	local CC = "src/client/Controllers/CombatClient.luau"

	local open = {
		los = function()
			return true
		end,
		rayDist = function(_, _, _, _, _, _, max)
			return max
		end,
		groundY = function()
			return 0
		end,
	}
	local function ids(): { string }
		local out = {}
		for id in A.list do
			table.insert(out, id)
		end
		table.sort(out)
		return out
	end

	---------------------------------------------------------------------------
	-- The headless sweep: every ability and weapon move, every rank and mod
	---------------------------------------------------------------------------

	test("Polish pass 3 #0: every ability and weapon move hits a robot at 85% of its stated reach", function()
		local n, bad = 0, {}
		for _, id in ids() do
			local row = A.list[id]
			for _, pick in { 1, 2 } do
				local eff = AbilityRules.effective(Config, id, AbilityRules.maxRank(row), pick)
				local reach = eff.range or eff.radius or 10
				local d = reach * 0.85
				local plan = CastPlan.build(
					eff,
					0,
					3,
					0,
					0,
					0,
					1,
					nil,
					{ { id = 1, x = 0, y = 3, z = d, r = 2 } },
					open,
					{}
				)
				n += 1
				if not plan then
					table.insert(bad, id .. " (no plan)")
				elseif
					(eff.coeff or 0) > 0
					and #plan.hits == 0
					and not plan.channel
					and not plan.field
					and not plan.delay
					and not plan.buff
					and not plan.ride
				then
					table.insert(bad, id)
				elseif plan.channel and #plan.channel.ids == 0 and (eff.coeff or 0) > 0 then
					table.insert(bad, id .. " (empty channel)")
				end
				-- never the same robot twice in one cast's hits
				if plan then
					local seen = {}
					for _, h in plan.hits do
						if seen[h.c.id] then
							table.insert(bad, id .. " (double hit)")
						end
						seen[h.c.id] = true
					end
				end
			end
		end
		check(#bad == 0, "every move hits at its reach: " .. table.concat(bad, ", "))
		check(n >= 800, "the sweep covered every row twice: " .. n)
	end)

	test(
		"Polish pass 3 #0: every damaging move breaks buildings where it lands (destroy everything)",
		function()
			local bad = {}
			for _, id in ids() do
				local eff = AbilityRules.effective(Config, id, 1, nil)
				local dmg = (eff.coeff or 0) > 0 or (eff.endCoeff or 0) > 0 or (eff.dropCoeff or 0) > 0
				if dmg and eff.shape ~= "buff" then
					local plan = CastPlan.build(eff, 0, 3, 0, 0, 0, 1, nil, {}, open, {})
					local lands = plan
						and (
							BuildingState.castStruct(plan.shape, plan.cx ~= nil)
							or BuildingState.LANDS[plan.shape]
						)
					if
						not (lands or eff.structAtEnd)
						or BuildingState.abilityStruct(Config.Destruction, eff) <= 0
					then
						table.insert(bad, id)
					end
				end
			end
			check(#bad == 0, "no damaging move leaves the city standing: " .. table.concat(bad, ", "))
		end
	)

	---------------------------------------------------------------------------
	-- Channels, beams, wind-ups and holds end when they should
	---------------------------------------------------------------------------

	test(
		"Polish pass 3 #1: a channel ends when the hero is stunned, lifted, Downed, blocking or carrying",
		function()
			local step = body(CS, "local function stepChannels(")
			check(
				string.find(step, "HeroService.disabled(hero)", 1, true) ~= nil,
				"a stun, knock-up or lift ends it"
			)
			check(string.find(step, "BlockService.blocking(hero)", 1, true) ~= nil, "a block ends it")
			check(string.find(step, "hero.carry", 1, true) ~= nil, "a carry ends it")
			check(string.find(step, "not hero.alive", 1, true) ~= nil, "Downed or defeated ends it")
			check(
				string.find(step, "endChannel(hero)", 1, true) ~= nil,
				"through endChannel (the devices' mark)"
			)
		end
	)

	test("Polish pass 3 #2: a channel that stops early stops drawing on every device", function()
		check(has(CS, "local CHANNEL_END = -9"), "the server's END mark")
		check(
			string.find(body(CS, "local function endChannel("), "r.x = CHANNEL_END", 1, true) ~= nil,
			"sent"
		)
		check(has(CS, "endChannel(hero) -- any new use ends a channel"), "a new cast sends it")
		check(has(SV .. "HeroService.luau", "HeroService.cutChannel(hero)"), "a stun sends it")
		check(has(CC, "local CHANNEL_END = -9"), "the device knows the mark")
		check(has(CC, "channelCut[cutKey(r.a, r.s)] = now"), "and notes the stop")
		check(has(CC, "if channelCut[key] then"), "another hero's held beam stops at the mark")
		check(has("src/client/Fx/CombatFx.luau", "if cut and cut() then"), "a flurry's slashes stop")
	end)

	test("Polish pass 3 #3: a charge a stun dropped lets go of its glow and slow on the server", function()
		local step = body(CS, "local function stepChannels(")
		check(string.find(step, "table.clear(hero.chargeAt)", 1, true) ~= nil, "the timed press is dropped")
		check(
			string.find(step, "CombatService.chargeEnded(hero)", 1, true) ~= nil,
			"the glow and the slow go"
		)
	end)

	test(
		"Polish pass 3 #4: a wind-up that ends with the hero stunned or lifted fizzles with the refund",
		function()
			check(has(CS, "BlockService.cutWindup(hero, num, row.id, full)"), "the cast never goes off")
			local cut = body(SV .. "BlockService.luau", "function BlockService.cutWindup(")
			check(
				string.find(cut, "GuardMath.refund(G, full)", 1, true) ~= nil,
				"the interrupt's cooldown back"
			)
			check(
				string.find(cut, "send(hero, { cut = num, cd = cd })", 1, true) ~= nil,
				"the device stumbles"
			)
		end
	)

	test(
		"Polish pass 3 #5: what followed a Downed hero ends quietly (no aura ticks round a kneeling hero)",
		function()
			local step = body(CS, "local function stepFields(")
			check(
				string.find(step, "f.follow and not hero.alive", 1, true) ~= nil,
				"a follow field of a downed hero"
			)
			check(string.find(step, "f.untilT, f.quiet = now, true", 1, true) ~= nil, "ends now")
			check(string.find(step, "now >= f.nextTick and not f.quiet", 1, true) ~= nil, "no more ticks")
			check(string.find(step, "not f.quiet then", 1, true) ~= nil, "no end blast")
		end
	)

	test("Polish pass 3 #6 #7: Downed or defeated ends the form, the ride and every hold", function()
		local down = body(CS, "function CombatService.heroDown(")
		for _, needle in
			{
				"endChannel(hero)",
				"CombatService.endSweep(hero, false)",
				"hero.windup.cancelled = true",
				"table.clear(hero.chargeAt)",
				'SetAttribute("Ride", nil)',
				"HeroService.endForm(hero)",
			}
		do
			check(string.find(down, needle, 1, true) ~= nil, "heroDown: " .. needle)
		end
		check(
			has(SV .. "DeathService.luau", "DeathService.combatCut = CombatService.heroDown"),
			"Downed calls it"
		)
		check(has(SV .. "DeathService.luau", "DeathService.combatCut(loser)"), "a PvP defeat calls it")
		check(has(CS, "CombatService.heroDown(hero)"), "a defeat calls it")
		local form = body(SV .. "HeroService.luau", "function HeroService.endForm(")
		check(string.find(form, "scaleBody(char, 1", 1, true) ~= nil, "the body back to its size")
		check(string.find(form, 'SetAttribute("Form", nil)', 1, true) ~= nil, "the look off")
		check(string.find(form, "hero.formToken", 1, true) ~= nil, "the form's own end timer cancelled")
	end)

	test("Polish pass 3 #8: a Downed hero lets go of a swing, wall, ceiling, ride or water run", function()
		local mc = src("src/client/Controllers/MoveController.luau")
		check(
			string.find(mc, 'return ccLeft("stun") or ccLeft("root") or downed()', 1, true) ~= nil,
			"held() counts Downed"
		)
		local a = string.find(mc, "local function downed(): boolean", 1, true) or math.huge
		local b = string.find(mc, "local function held(): boolean", 1, true) or 0
		check(a < b, "downed() is defined before held() reads it")
	end)

	test("Polish pass 3 #9: a power or weapon swap drops what was held", function()
		local hold = body(SV .. "WeaponService.luau", "local function hold(")
		check(string.find(hold, "CombatService.endSweep(hero, false)", 1, true) ~= nil, "the beam stops")
		check(
			string.find(hold, "CombatService.chargeEnded(hero)", 1, true) ~= nil,
			"the charge's glow and slow go"
		)
		check(
			string.find(hold, "CombatService.endChannel(hero)", 1, true) ~= nil,
			"a channel stops (with its mark)"
		)
		check(has(CC, "CombatClient.dropHold()"), "the device drops the aim and the pose")
	end)

	---------------------------------------------------------------------------
	-- Weapon and power combos
	---------------------------------------------------------------------------

	test("Polish pass 3 #10: network jitter no longer restarts a combo string", function()
		local slack = Config.Combat.comboSlack
		check(type(slack) == "number" and slack > 0 and slack <= 0.5, "a small slack: " .. tostring(slack))
		-- the device pressed 0.95 s after the last hit (step 2 shown); the press reached the server 1.15 s after
		check(AbilityRules.comboStep(10, 1, 11.15, 4) == 1, "the server alone restarted the string")
		check(AbilityRules.comboClaim(10, 1, 11.15, 4, 2, slack) == 2, "the device's next step is kept")
		-- never a skip to the finisher, never a step out of order, never past the slack
		check(AbilityRules.comboClaim(10, 1, 10.5, 4, 4, slack) == 2, "a skip gets the server's own step")
		check(AbilityRules.comboClaim(10, 2, 10.5, 4, 2, slack) == 3, "a repeat gets the server's own step")
		check(AbilityRules.comboClaim(10, 1, 11.6, 4, 2, slack) == 1, "a press long after starts again")
		check(AbilityRules.comboClaim(10, 3, 10.4, 4, 1, slack) == 1, "the device's fresh string")
		check(AbilityRules.comboClaim(10, 4, 10.4, 4, 1, slack) == 1, "the string wraps after the finisher")
		check(AbilityRules.comboClaim(10, 1, 10.4, 4, nil, slack) == 2, "no claim: the server's step")
		check(AbilityRules.comboClaim(10, 1, 10.4, 4, 9, slack) == 2, "a step out of range is ignored")
		-- the remote carries it and every M1 combo fits it
		local schema = Remotes.CombatUse.schema :: { any }
		check(
			#schema == 6 and schema[6].optional == true and schema[6].max == 8,
			"CombatUse's 6th arg: the step"
		)
		for _, id in ids() do
			local row = A.list[id]
			if row.hits then
				check(#row.hits <= 8, id .. " fits the claim's range")
				check(row.cd < AbilityRules.COMBO_GAP, id .. " can chain inside the gap")
			end
		end
		check(has(CC, "if eff.hits then step else nil"), "the device sends its step")
		check(has(CS, "eff.comboClaim,"), "the server reads it")
	end)

	test("Polish pass 3 #11: a combo's last hit lands as a finisher on the device", function()
		check(has(CC, "if row and row.hits and r.m == #row.hits and r.k == K.CAST then"), "the last step")
		check(has(CC, "heavyRow = true"), "is a heavy blow (hit-stop, kick, sparks)")
	end)

	test("Polish pass 3 #12: a lapsed recast window shows its cooldown on the HUD", function()
		local state: AbilityRules.RecastState = {}
		local eff = { recast = true }
		local cd = AbilityRules.afterUse(state, "DashStrike", eff, 0, 8)
		check(cd == 0.35, "the short gap for the free recast")
		check(AbilityRules.recastLeft(state, "DashStrike", 2) == 0, "nothing owed while the window is open")
		check(not AbilityRules.blocked(state, "DashStrike", 2), "and it can be cast")
		local left = AbilityRules.recastLeft(state, "DashStrike", 4)
		check(math.abs(left - 4) < 1e-6, "lapsed at 3 s: 4 s of the 8 still owed, got " .. left)
		check(AbilityRules.blocked(state, "DashStrike", 4), "which blocks it")
		check(AbilityRules.recastLeft(state, "DashStrike", 9) == 0, "and is paid by 8 s")
		check(has(CC, "AbilityRules.recastLeft(recast, id, now)"), "the HUD's ring reads it")
	end)

	---------------------------------------------------------------------------
	-- Where it lands: the aim preview and the caster's own drawing
	---------------------------------------------------------------------------

	test("Polish pass 3 #13: a leap with no time of its own lands when the hero does", function()
		local eff = AbilityRules.effective(Config, "ProwlerShift", 1)
		check(eff.time == nil, "Prowler Shift has no time of its own")
		local plan = CastPlan.build(eff, 0, 3, 0, 0, 0, 1, nil, {}, open, {}) :: any
		check(plan.delay == CastPlan.LEAP_TIME, "the server lands it after LEAP_TIME")
		check(has(CC, "eff.time or CastPlan.LEAP_TIME"), "and the device flies it that long")
		check(not has(CC, "eff.time or 1.1"), "(not 1.1 s)")
	end)

	-- the ring the preview draws, by the same sums as Fx.AimPreview (the hero at the origin, feet on the ground)
	local function previewSpot(eff: any, ax: number, az: number): (number, number)
		local kind = CastPlan.previewKind(eff)
		if kind == "self" then
			return 0, 0
		end
		local d = math.min(math.sqrt(ax * ax + az * az), CastPlan.previewReach(eff))
		local l = math.sqrt(ax * ax + az * az)
		return ax / l * d, az / l * d
	end

	-- the open street with its ground at y = 0 (the server's ray stops on the ground too)
	local street = {
		los = open.los,
		groundY = open.groundY,
		rayDist = function(_, oy, _, _, dy, _, max)
			if dy < -1e-4 then
				return math.min(max, oy / -dy)
			end
			return max
		end,
	}

	test("Polish pass 3 #14 #15: every area's aim ring sits where the cast lands", function()
		local checked, bad = 0, {}
		for _, id in ids() do
			local eff = AbilityRules.effective(Config, id, 1)
			local kind = CastPlan.previewKind(eff)
			if kind == "self" or kind == "area" or kind == "land" then
				-- aimed at a point 30 studs ahead on the street
				local d = math.sqrt(30 * 30 + 3 * 3)
				local plan = CastPlan.build(eff, 0, 3, 0, 0, -3 / d, 30 / d, nil, {}, street, {}) :: any
				local px, pz
				if eff.shape == "wall" or eff.shape == "ramp" then
					local p = plan.pieces[1]
					if eff.shape == "wall" then
						p = plan.pieces[math.ceil(#plan.pieces / 2)]
					end
					px, pz = p[1], p[3]
				elseif eff.shape == "leap" then
					px, pz = plan.ex, plan.ez
				else
					px, pz = plan.cx or 0, plan.cz or 0
				end
				local sx, sz = previewSpot(eff, 0, 30)
				if eff.shape == "leap" then
					-- the device draws a leap's ring where CastPlan.leapLand puts it (it can carry past the aim)
					local lx, _, lz = CastPlan.leapLand(0, 3, 0, 0, -3 / d, 30 / d, eff.range, street)
					sx, sz = lx, lz
				end
				checked += 1
				if math.abs(sx - px) > 3.5 or math.abs(sz - pz) > 3.5 then
					table.insert(bad, string.format("%s (%s: ring %.0f, lands %.0f)", id, kind, sz, pz))
				end
			end
		end
		check(#bad == 0, "every ring matches its landing: " .. table.concat(bad, ", "))
		check(checked > 80, "fields, novas, launches, leaps, throws, placed things: " .. checked)
		check(CastPlan.previewKind(A.list.StaticField) == "self", "Static Field drops at the feet")
		check(CastPlan.previewKind(A.list.TurretDrop) == "self", "the Sentry stands where you stand")
		check(CastPlan.previewKind(A.list.StonePillar) == "self", "Stone Pillar hits where you leave")
		check(CastPlan.previewKind(A.list.GravityWell) == "area", "Gravity Well goes to the aim")
		check(CastPlan.previewKind(A.list.MeteorLeap) == "land", "Meteor Leap shows its landing ring")
		check(CastPlan.previewKind(A.list.LiftAndThrow) == "land", "a throw shows where it lands")
		check(has("src/client/Fx/AimPreview.luau", "CastPlan.previewKind(eff)"), "AimPreview uses it")
		check(has(CC, "landAt = Vector3.new(lx, ly - 3, lz)"), "a leap's ring at its landing")
	end)

	test("Polish pass 3 #16: a ground line's aim runs flat along the street", function()
		check(A.list.GroundSpark.ground == true, "Ground Spark runs along the street")
		check(
			has("src/client/Fx/AimPreview.luau", "if eff.ground then"),
			"its strip is drawn flat at the feet"
		)
	end)

	test("Polish pass 3 #17: a robot half inside a slash is hit (its body, not only its centre)", function()
		-- a big robot (radius 4) 8 studs off, its centre 55 degrees off the aim of a 90 degree arc
		local a = math.rad(55)
		local big = { id = 1, x = math.sin(a) * 8, y = 0, z = math.cos(a) * 8, r = 4 }
		local small = { id = 2, x = math.sin(math.rad(70)) * 8, y = 0, z = math.cos(math.rad(70)) * 8, r = 1 }
		local got = HitQuery.coneAll(0, 0, 0, 0, 0, 1, 12, 90, { big, small })
		local hitBig, hitSmall = false, false
		for _, c in got do
			hitBig = hitBig or c.id == 1
			hitSmall = hitSmall or c.id == 2
		end
		check(hitBig, "the big robot's edge is inside the arc")
		check(not hitSmall, "a small robot well outside is still missed")
		-- behind the hero is never hit
		local back = HitQuery.coneAll(0, 0, 0, 0, 0, 1, 12, 90, { { id = 3, x = 0, y = 0, z = -6, r = 4 } })
		check(#back == 0, "nothing behind")
	end)

	test(
		"Polish pass 3 #18: every field thrown at the aim reaches it (five weapon moves fell on the hero)",
		function()
			for _, id in ids() do
				local eff = AbilityRules.effective(Config, id, 1)
				if eff.shape == "field" and eff.at == "aim" then
					check((eff.range or 0) >= 30, id .. " has a range: " .. tostring(eff.range))
					local plan = CastPlan.build(eff, 0, 3, 0, 0, 0, 1, nil, {}, open, {}) :: any
					check(plan.cz >= 30, id .. " lands out at the aim, not at the feet: " .. plan.cz)
				end
			end
			local bare = CastPlan.build(
				{ shape = "field", at = "aim", radius = 8, duration = 2 },
				0,
				3,
				0,
				0,
				0,
				1,
				nil,
				{},
				open,
				{}
			) :: any
			check(bare.cz == CastPlan.AIM_RANGE, "a row with no range still goes AIM_RANGE out")
		end
	)

	---------------------------------------------------------------------------
	-- Damage numbers
	---------------------------------------------------------------------------

	test(
		"Polish pass 3 #19: rank 2 raises every damage number, not only coeff (Grenade Roll gained nothing)",
		function()
			local r1 = AbilityRules.effective(Config, "GrenadeRoll", 1)
			local r2 = AbilityRules.effective(Config, "GrenadeRoll", 2)
			check((r1.coeff or 0) == 0 and (r1.dropCoeff or 0) > 0, "Grenade Roll's hit is its dropCoeff")
			check(math.abs(r2.dropCoeff - r1.dropCoeff * (1 + A.rankCoeff)) < 1e-6, "rank 2 raises it 10%")
			for _, pair in
				{
					{ "PolarityFlip", "clashCoeff" },
					{ "PulseBound", "landCoeff" },
					{ "SpiritSwap", "ripCoeff" },
				}
			do
				local a = AbilityRules.effective(Config, pair[1], 1)[pair[2]]
				local b = AbilityRules.effective(Config, pair[1], 2)[pair[2]]
				check(b > a, pair[1] .. "'s " .. pair[2] .. " grows with rank")
			end
			-- a super's minions keep their own tuning (no x1.6 on them), but rank still raises them
			local e1 = AbilityRules.effective(Config, "ElderwoodRising", 1)
			check(e1.minionCoeff == A.list.ElderwoodRising.minionCoeff, "no super multiplier on minions")
			-- the basics stay as they are (no ranks)
			check(
				AbilityRules.effective(Config, "ZapBolt", 5).coeff == A.list.ZapBolt.coeff,
				"basics unranked"
			)
		end
	)

	test("Polish pass 3 #20: an awakened super hits harder in every damage number", function()
		local use = body(CS, "function CombatService.use(")
		-- (polish pass 17) the sum moved into Awakening.boostSuper, called with AbilityRules.SCALED (the device too)
		check(
			string.find(use, "for _, k in AbilityRules.SCALED do", 1, true) ~= nil
				or string.find(use, "Awakening.boostSuper(Config, eff, AbilityRules.SCALED)", 1, true)
					~= nil,
			"all of SCALED"
		)
		check(table.find(AbilityRules.SCALED, "endCoeff") ~= nil, "the end blasts among them")
	end)

	---------------------------------------------------------------------------
	-- Destruction from powers (nate's top pillar: destroy EVERYTHING)
	---------------------------------------------------------------------------

	test(
		"Polish pass 3 #21-#27: combos, echoes, counters, bursts, drops, end blasts and last blows break things",
		function()
			check(
				string.find(
					body(CS, "local function comboCheck("),
					'structural({ slot = "super" }, mid',
					1,
					true
				) ~= nil,
				"#21 a team-up combo breaks the block like a super"
			)
			check(
				string.find(body(CS, "local function echo("), "structural(share", 1, true) ~= nil,
				"#22 echoes"
			)
			check(
				string.find(body(CS, "local function riposte("), "structural(eff, landPoint(", 1, true) ~= nil,
				"#23 a counter cracks the wall behind the robot"
			)
			check(has(CS, "every marked burst (Flashpoint, Night Mark, Overload Exit)"), "#24 delayed bursts")
			check(has(CS, "the held robot's drop or pop cracks the street"), "#25 the end of a hold")
			check(
				string.find(
					body(CS, "local function stepFields("),
					"local endBlast = eff.structAtEnd or",
					1,
					true
				) ~= nil,
				"#26 a field's end blast"
			)
			check(has(CS, "the channel's last blow cracks the wall or street"), "#27 a channel's last blow")
			-- the numbers are the move's own (BuildingState.abilityStruct): a combo blast is a super's
			local DS = Config.Destruction
			check(
				BuildingState.abilityStruct(DS, { slot = "super" }) == DS.superStruct * DS.superStructMult,
				"a combo breaks as much as a super"
			)
		end
	)

	test("Polish pass 3 #28 #29: your own line draws where its hits land (pierce, twin)", function()
		check(
			has(CC, "local d = if eff.pierce then eff.range else rayDist(origin, ld, eff.range)"),
			"#28 pierce"
		)
		check(has(CC, "CastPlan.twinDir(ld.X, ld.Z)"), "#29 the twin line")
		-- the twin line is the plan's own
		local eff = { shape = "line", coeff = 1, range = 40, width = 4, twin = true }
		local plan = CastPlan.build(eff, 0, 3, 0, 0, 0, 1, nil, {}, open, {}) :: any
		local tx, tz = CastPlan.twinDir(0, 1)
		check(
			math.abs(plan.twin[1] - tx * 40) < 1e-6 and math.abs(plan.twin[3] - tz * 40) < 1e-6,
			"same direction"
		)
	end)
end
