-- Evil twin parity (missions lane sweep 2026-11-22, Everything Left 695; nate: "Evil twin should have same
-- mobility, power, weapon? Appearance, everything"). What this proves headless: the twin's brain folds in its
-- hero's pick and held weapon (a plain spawn fights as before); a twin whose hero cannot fly never flies; every
-- ground twin closes the gap in its hero's mobility with a telegraph (a ring where it lands, or a lane) shown for
-- the whole wind-up and flight, travels the whole way (no teleport), hits only a grounded hero still inside the
-- ring, and stands open after; a hit makes a speedster or acrobat twin sidestep, never into a wall; every device
-- draws the same brain, the hero's weapon and height, and the closer's poses and lines.
-- Called from tests/run.luau. ONLY="Twin parity" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local EnemySim = require("../src/shared/EnemySim")
	local FakeRules = require("../src/shared/FakeRules")
	local Status = require("../src/shared/Status")
	local NpcAnim = require("../src/shared/NpcAnim")

	local TW = Config.Enemies.EvilTwin.twin
	local PICKS = Config.Move.mobilityOrder

	-- one twin of `path` with `mob` against a hero standing `dist` studs off; run `secs`, return the events
	local function duel(path: string, mob: string?, dist: number, secs: number, opts: { [string]: any }?)
		local o = opts or {}
		local sim = EnemySim.new(Config, { heightAt = o.heightAt })
		local e = EnemySim.spawnTwin(sim, path, 0, 20, 0, 12, mob, o.wfam) :: any
		if e.ai ~= "flyer" then
			e.y = EnemySim.halfHeight(e.cfg)
		end
		e.target = 1
		e.nextTravel = 0.2 -- (in play it waits 1.5 s after it spawns to be read first)
		local hero = { id = 1, x = 0, y = 3, z = -dist, alive = true, lx = 0, lz = 1 }
		local log = {}
		local t = 0
		while t < secs do
			t += 0.05
			if o.each then
				o.each(sim, e, hero, t)
			end
			EnemySim.step(sim, t, { hero })
			table.insert(log, { k = "trace", at = t, ey = e.y })
			for _, ev in EnemySim.drainEvents(sim) do
				ev.at = t
				ev.ey = e.y
				table.insert(log, ev)
			end
		end
		return sim, e, hero, log
	end

	test("Twin parity: the brain takes its hero's pick and weapon", function()
		for _, path in { "Volt", "Titan", "Blade", "Earth" } do
			local plain = FakeRules.twinCfg(Config, path)
			check(plain.travel == nil and plain.mob == nil, path .. ": a plain twin fights as before")
		end
		check(FakeRules.twinCfg(Config, "Volt", "flight").ai == "flyer", "a flying blaster's twin flies")
		check(FakeRules.twinCfg(Config, "Volt", "flight").travel == nil, "a flyer needs no gap closer")
		for _, mob in PICKS do
			if mob ~= "flight" then
				local c = FakeRules.twinCfg(Config, "Volt", mob)
				check(c.ai ~= "flyer" and c.flies == false, "a " .. mob .. " blaster's twin fights on foot")
				check(c.travel ~= nil and c.travel.kind ~= nil, "a " .. mob .. " twin has its pick's closer")
			end
		end
		check(FakeRules.twinCfg(Config, "Titan", "flight").travel.kind == "swoop", "a flying brawler swoops")
		check(FakeRules.twinCfg(Config, "Titan", "leap").travel.kind == "leap", "a leaper leaps")
		check(FakeRules.twinCfg(Config, "Titan", "swing").travel.kind == "swing", "a swinger swings")
		check(FakeRules.twinCfg(Config, "Titan", "acrobat").dodge ~= nil, "an acrobat flips aside")
		check(
			FakeRules.twinCfg(Config, "Titan", "speed").speed > FakeRules.twinCfg(Config, "Titan").speed * 1.3,
			"a speedster's twin runs faster"
		)
		check(FakeRules.twinCfg(Config, "Volt", "speed", "one").ai == "sneak", "a sword hero's twin duels")
		check(FakeRules.twinCfg(Config, "Titan", "leap", "ranged").ai == "sniper", "a gun hero's twin shoots")
		check(FakeRules.twinCfg(Config, "Volt", "flight", "nope").wfam == nil, "an unknown family is ignored")
		for fam in TW.weapons do
			check(TW.styles[TW.weapons[fam]] ~= nil, fam .. " maps to a real brain")
		end
		check(
			FakeRules.twinCfg(Config, "Titan", "leap") == FakeRules.twinCfg(Config, "Titan", "leap"),
			"cached"
		)
	end)

	test(
		"Twin parity: every closer is telegraphed, travels, hits a grounded hero and leaves an opening",
		function()
			for _, mob in PICKS do
				for _, path in { "Titan", "Shadow", "Earth", "Gunslinger" } do
					local cfg = FakeRules.twinCfg(Config, path, mob)
					local row = cfg.travel
					if row then
						local dist = math.clamp((row.min + row.max) / 2, row.min + 2, 60)
						local _, e, _, log = duel(path, mob, dist, 6)
						local wind, launch, land, warnAt, hitAfter = nil, nil, nil, nil, nil
						local peak = -math.huge
						for _, ev in log do
							if ev.k == "travel" and ev.stage == 1 and not wind then
								wind = ev.at
							elseif ev.k == "travel" and ev.stage == 2 and wind and not launch then
								launch = ev.at
							elseif ev.k == "travel" and ev.stage == 3 and launch and not land then
								land = ev.at
							end
						end
						for _, ev in log do
							if ev.k == "warn" and wind and not warnAt and math.abs(ev.at - wind) < 1e-6 then
								warnAt = ev
							end
							if ev.k == "trace" and launch and land and ev.at >= launch and ev.at < land then
								peak = math.max(peak, ev.ey)
							end
							if ev.k == "hit" and ev.melee and land and math.abs(ev.at - land) < 1e-6 then
								hitAfter = true
							end
						end
						local tag = path .. "/" .. mob
						check(
							wind ~= nil and launch ~= nil and land ~= nil,
							tag .. ": winds up, goes and lands"
						)
						if wind and launch and land then
							check(warnAt ~= nil, tag .. ": the ring or lane shows as it winds up")
							check(
								warnAt ~= nil and warnAt.t >= row.wind + row.air - 1e-6,
								tag .. ": the warning lasts the wind-up and the flight"
							)
							check(launch - wind >= row.wind - 0.06, tag .. ": the wind-up is readable")
							check(
								land - launch >= row.air - 0.06,
								tag .. ": it travels the whole way (no blink)"
							)
							check(hitAfter == true, tag .. ": a hero standing in it is hit on the landing")
							if row.arc > 0 then
								check(
									peak > EnemySim.halfHeight(e.cfg) + row.arc * 0.5,
									tag .. ": up along its arc"
								)
							end
						end
					end
				end
			end
			-- the opening: it lands and stands there dazed
			local _, e, _, log = duel("Titan", "leap", 50, 6)
			local land
			for _, ev in log do
				if ev.k == "travel" and ev.stage == 3 then
					land = ev.at
					break
				end
			end
			check(land ~= nil, "the leap lands")
			local sim2 = EnemySim.new(Config, {})
			local e2 = EnemySim.spawnTwin(sim2, "Titan", 0, 3, 0, 12, "leap") :: any
			check(e2.cfg.travel.recover > 0.5, "a leap's landing leaves a real window")
			check(e.tv == nil, "the closer is over")
		end
	)

	test("Twin parity: a hero who steps out of the ring, or jumps, is not hit", function()
		-- the hero walks 20 studs to the side as soon as the ring shows
		local moved = false
		local _, _, _, log = duel("Titan", "leap", 50, 3, {
			each = function(_sim, tw, hero, _t)
				if tw.tv then
					moved = true
				end
				if moved then
					hero.x = 20
				end
			end,
		})
		local landHit = false
		local land
		for _, ev in log do
			if ev.k == "travel" and ev.stage == 3 and not land then
				land = ev.at
			end
		end
		for _, ev in log do
			if land and ev.k == "hit" and math.abs(ev.at - land) < 1e-6 then
				landHit = true
			end
		end
		check(land ~= nil and not landHit, "stepped out of the ring: no hit")
		-- a hero in the air over the spot
		local jumped = false
		local _, _, _, log2 = duel("Titan", "leap", 50, 3, {
			each = function(_sim, tw, hero, _t)
				if tw.tv then
					jumped = true
				end
				if jumped then
					hero.y = 14
				end
			end,
		})
		local hit2, land2 = false, nil
		for _, ev in log2 do
			if ev.k == "travel" and ev.stage == 3 and not land2 then
				land2 = ev.at
			end
		end
		for _, ev in log2 do
			if land2 and ev.k == "hit" and math.abs(ev.at - land2) < 1e-6 then
				hit2 = true
			end
		end
		check(land2 ~= nil and not hit2, "jumped over the pound: no hit")
	end)

	test("Twin parity: the rush stops at a wall, a stunned wind-up is dropped", function()
		-- a wall 20 studs out
		local _, e, _, log = duel("Titan", "speed", 50, 3, {
			heightAt = function(_x, z)
				return if z < -20 and z > -24 then 40 else 0
			end,
		})
		for _, ev in log do
			if ev.k == "travel" and ev.stage == 2 then
				check(ev.tz >= -20, "the rush ends before the wall")
				break
			end
		end
		check(e.z >= -20, "it never passes through the wall")
		-- stunned while it crouches: no landing without its warning
		local landed = false
		local stunned = false
		local _, _, _, log2 = duel("Titan", "leap", 50, 4, {
			each = function(_sim, tw, _hero, t)
				if not stunned and tw.tv and tw.tv.phase == "wind" then
					stunned = true
					Status.apply(tw.status, "stun", 1.5, t)
				end
			end,
		})
		local firstWind
		for _, ev in log2 do
			if ev.k == "travel" and ev.stage == 1 and not firstWind then
				firstWind = ev.at
			end
			if firstWind and ev.k == "travel" and ev.stage == 2 and ev.at < firstWind + 1.5 then
				landed = true
			end
		end
		check(stunned and not landed, "a stun in the crouch cancels the leap")
	end)

	test("Twin parity: a speedster or acrobat twin sidesteps a hit, never into a wall", function()
		for _, mob in { "speed", "acrobat" } do
			local dashed = false
			local _, _, _, log = duel("Titan", mob, 8, 2, {
				each = function(sim, tw, _hero, t)
					if math.abs(t - 1.0) < 0.026 then
						EnemySim.damage(sim, tw.id, 50, 1, 0, -8)
					end
				end,
			})
			for _, ev in log do
				if ev.k == "dash" and ev.at >= 1.0 and ev.at < 1.3 then
					dashed = true
				end
			end
			check(dashed, mob .. ": a hit makes it sidestep")
		end
		-- walls on both sides: it stays put
		local _, e, _, _ = duel("Titan", "acrobat", 8, 2, {
			heightAt = function(x, _z)
				return if math.abs(x) > 3 then 40 else 0
			end,
			each = function(sim, tw, _hero, t)
				if math.abs(t - 1.0) < 0.026 then
					EnemySim.damage(sim, tw.id, 50, 1, 0, -8)
				end
			end,
		})
		check(math.abs(e.x) <= 3, "no sidestep through a wall")
	end)

	test("Twin parity: every device draws the same twin", function()
		local svc = fs.readFile("src/server/Services/EnemyService.luau")
		check(
			string.find(svc, "EnemySim.spawnTwin(sim, path, pos.X, pos.Y, pos.Z, level, mob, wfam)", 1, true)
				~= nil,
			"the server builds it from its hero's pick and weapon"
		)
		check(string.find(svc, "mob = e.cfg.mob", 1, true) ~= nil, "the pick reaches devices")
		check(
			string.find(svc, "WeaponRules.lookOf(profile, weaponId)", 1, true) ~= nil,
			"the weapon look too"
		)
		check(string.find(svc, "EnemyService.TRAVEL", 1, true) ~= nil, "the closer is on the wire")
		local er = fs.readFile("src/client/Controllers/EnemyRenderer.luau")
		check(
			string.find(er, "FakeRules.twinCfg(Config, ident and ident.path, ident and ident.mob", 1, true)
				~= nil,
			"devices build the same brain"
		)
		check(
			string.find(er, "LookKit.build, model, built, weapon", 1, true) ~= nil,
			"it holds its hero's weapon"
		)
		check(
			string.find(er, "fakeLayout(heroLook, body.height, ident", 1, true) ~= nil,
			"and has its height"
		)
		local cc = fs.readFile("src/client/Controllers/CombatClient.luau")
		check(string.find(cc, "kind == TRAVEL", 1, true) ~= nil, "devices draw the closer")
		check(string.find(cc, "SwingFx.robotLine(", 1, true) ~= nil, "the swing has its line")
		for _, kind in { "swoop", "rush", "leap", "flip", "swing" } do
			check(EnemySim.TRAVEL_KINDS[kind] ~= nil, kind .. " has a wire number")
			local clip = NpcAnim.robotClip("brute", "travel_" .. kind)
			check(clip ~= nil and NpcAnim.CLIPS[clip] ~= nil, kind .. " has its pose")
		end
		check(NpcAnim.CLIPS[NpcAnim.robotClip("sneak", "travelWind") :: string] ~= nil, "the crouch pose")
	end)
end
