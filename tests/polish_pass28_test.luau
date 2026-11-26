-- The twenty-eighth polish pass (2026-11-26): weapons end to end, how they play and progress (the 40 weapons'
-- M1 combos and Z X C V, Mastery, weapon ranks, switching between the power on key 1 and the weapon on key 2, the
-- holds, swing trails, hit feel, touch and pad paths). No new feature, no save change. #0 is the Mastery pace table:
-- for the free Bare Fists, the 800-Credit Sword and Blaster Pistol at levels 1, 15 and 40, the minutes of play to open
-- X, C and V and to reach max Mastery, from the weapon kit's real hit rate (tests/balance_sim.luau Sim.fight: M1
-- swings and the open moves on one street robot, BurglarBot at the hero's level) and the robots it beats a minute.
-- The list is notes/Polish Pass.md ("Twenty-eighth pass"); the Studio checks are notes/Tasks.md 2850-2899. Called
-- from tests/run.luau:
--   require("./polish_pass28_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 28" runs just these (PACE_REPORT=1 prints the pace and family tables).
--
-- The pace model: a player in the city fights robots for FIGHT of the minute (the rest is travel, rescues, story,
-- menus), the weapon held the whole fight (a weapon main; a player mixing power and weapon takes about twice as long),
-- landing UPTIME of the sim's hits and taking RETARGET s between robots. Each robot pays its hits (perHit) and the kill
-- (perKill). Only Mastery's own numbers (Config.Weapons.mastery) and the weapon rows are read from the game.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local Sim = require("./balance_sim")
	local Formulas = require("../src/shared/Formulas")
	local AbilityRules = require("../src/shared/AbilityRules")
	local WeaponRules = require("../src/shared/WeaponRules")
	local Cooldowns = require("../src/shared/Cooldowns")
	local KnockRules = require("../src/shared/KnockRules")
	local FxPlan = require("../src/shared/FxPlan")
	local Remotes = require("../src/shared/Remotes")
	local W = Config.Weapons
	local M = W.mastery
	local A = Config.Abilities.list
	local report = process.env.PACE_REPORT == "1"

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
	-- the body of a function in a file: from its header to the next top-level `end`
	local function body(path: string, header: string): string
		local s = src(path)
		local a = string.find(s, header, 1, true)
		if not a then
			return ""
		end
		local b = string.find(s, "\nend\n", a, true) or #s
		return string.sub(s, a, b)
	end
	local SV = "src/server/Services/"
	local CS = SV .. "CombatService.luau"
	local WS = SV .. "WeaponService.luau"
	local CC = "src/client/Controllers/CombatClient.luau"

	---------------------------------------------------------------------------
	-- #0 the Mastery pace table
	---------------------------------------------------------------------------
	local FIGHT, UPTIME, RETARGET = 0.5, 0.8, 1.0
	local KIND = "BurglarBot"
	local LEVELS = { 1, 15, 40 }
	local PACE_WEAPONS = { 1, 5, 25 } -- Bare Fists (free), Sword and Blaster Pistol (800 Credits)

	local function heroAt(level: number): any
		local h = Sim.weaponHero(Config, level)
		if level < 5 then
			-- a brand new hero: no gear yet (Sim.gear starts at level 5's)
			h.power = Formulas.power(Config, level, 0)
			h.critMult = 1
			h.focus = 0
		end
		return h
	end

	-- Mastery points a minute of play with the first `keys` of Z X C V open, and the robot's numbers
	local function rate(level: number, id: number, keys: number): (number, number, number)
		local h = heroAt(level)
		local skills, basic = Sim.weaponRows(Config, id)
		local lo = {}
		for i = 1, math.min(keys, #skills) do
			local r = skills[i]
			table.insert(lo, { row = r, eff = AbilityRules.effective(Config, r.id, h.skillRank) })
		end
		local hp = Formulas.enemyHealth(Config, KIND, level) / UPTIME
		local f = Sim.fight(Config, h, lo, nil, basic, { seconds = 60, weapon = true, hp = hp })
		local hits = f.log.basic
		for _, n in f.log.casts do
			hits += n
		end
		local each = f.time + RETARGET
		local perRobot = hits * M.perHit + M.perKill
		return FIGHT * 60 / each * perRobot, f.time, hits
	end

	-- minutes of play to open X, C, V and to reach max
	local function pace(level: number, id: number): { number }
		local need = { M.skills.X, M.skills.C, M.skills.V, M.max }
		local out, t, at = {}, 0, 0
		for k = 1, 4 do
			local goal = WeaponRules.masteryPoints(Config, need[k])
			t += (goal - at) / rate(level, id, k)
			at = goal
			out[k] = t
		end
		return out
	end

	test(
		"Polish pass 28 #0: Mastery opens X inside a session, V inside 45 minutes, max a long goal",
		function()
			if report then
				print("  Mastery pace (minutes of play, weapon held in fights): X / C / V / max")
			end
			for _, level in LEVELS do
				for _, id in PACE_WEAPONS do
					local p = pace(level, id)
					local r1, ttk, hits = rate(level, id, 1)
					if report then
						print(
							string.format(
								"  L%-2d %-15s robot %.1f s, %d hits, %3.0f pts/min: X %5.1f  C %5.1f  V %5.1f  max %6.1f",
								level,
								W.list[id][3],
								ttk,
								hits,
								r1,
								p[1],
								p[2],
								p[3],
								p[4]
							)
						)
					end
					local name = string.format("%s at %d", W.list[id][3], level)
					check(p[1] <= 10, name .. ": X opens inside 10 minutes of play")
					check(p[2] <= 30, name .. ": C inside 30 minutes")
					check(p[3] <= 45, name .. ": V inside 45 minutes")
					-- (at 40 points a level all the way: max in 21-28 minutes of play at levels 15 and 40)
					check(p[4] >= 45, name .. ": max Mastery is a long goal (45 minutes or more of play)")
					check(p[4] <= 150, name .. ": and no grind wall (2.5 hours or less with the weapon held)")
				end
			end
			-- before (pass 27's code): M1 at an HQ training dummy paid perHit a swing, forever, with nothing fought
			local swings = 60 / A.W5M1.cd
			local xAtDummy = WeaponRules.masteryPoints(Config, M.skills.X) / swings
			if report then
				print(string.format(
					"  before: the Sword's M1 at an HQ dummy %d pts/min, X in %.1f min, max in %.0f min; now 0",
					swings,
					xAtDummy,
					12000 / swings -- (max then: 300 levels of 40)
				))
			end
			check(xAtDummy < 10, "(the dummy farm opened X as fast as fighting did: the reason for #1)")
		end
	)

	---------------------------------------------------------------------------
	-- #1 to #2, #8, #9: what earns Mastery
	---------------------------------------------------------------------------
	test("Polish pass 28 #1: weapon Mastery only from machines in a real fight", function()
		local cand = body(CS, "local function masteryCand(")
		check(string.find(cand, "c.hero or c.copy", 1, true) ~= nil, "never a player or a Mirror Double copy")
		check(
			string.find(cand, "t.fight == true", 1, true) ~= nil,
			"a combat target only when it is a boss fight's"
		)
		check(has(CS, "return #list, masteryCount(list)"), "hitArea counts the Mastery hits")
		check(
			has(CS, "local mastery = math.min(count, real or count)"),
			"gainFor fires WeaponHits with the Mastery hits only"
		)
		check(has(CS, "gainFor(hero, eff, #plan.hits, planReal)"), "a cast's direct hits too")
		check(has(CS, "gainFor(hero, eff, #live, real)"), "and a channel's ticks")
		check(
			has(SV .. "BossService.luau", "fight = true"),
			"a world or mission boss's parts are a real fight"
		)
		for _, f in { "HqService.luau", "HallService.luau", "SiteKit.luau", "DevService.luau" } do
			check(not has(SV .. f, "fight = true"), f .. ": dummies, the boss sim and props earn none")
		end
	end)

	test(
		"Polish pass 28 #2: a kill's Mastery only for a robot, not a breakable prop or the boss sim",
		function()
			local killed = body(WS, "function WeaponService.init()")
			check(
				string.find(killed, 'hero.held == "weapon" and not (e and e.target)', 1, true) ~= nil,
				"targets (props, the HQ boss sim, weak points) pay no perKill"
			)
		end
	)

	test("Polish pass 28 #8: a weapon's counter earns Mastery", function()
		local rip = body(CS, "local function riposte(")
		check(
			string.find(rip, "CombatService.WeaponHits:Fire(hero, eff.weapon, 1)", 1, true) ~= nil,
			"Counter Stance, Sheathe Counter and Catch land a Mastery hit"
		)
		local counters = 0
		for _, id in W.playable do
			for _, key in W.keys do
				local r = A["W" .. id .. key]
				if r and r.buff == "parry" then
					counters += 1
					check((r.coeff or 0) > 0, r.name .. " counters with a hit")
				end
			end
		end
		check(counters >= 3, "the counter weapons")
	end)

	test("Polish pass 28 #9: a weapon's field earns Mastery like a channel", function()
		local fields = body(CS, "local function stepFields(")
		check(
			string.find(fields, "if eff.weapon and f.coeff > 0 then", 1, true) ~= nil,
			"weapon fields count"
		)
		check(
			string.find(fields, "masteryCount(inside)", 1, true) ~= nil,
			"only robots inside, once a second"
		)
	end)

	---------------------------------------------------------------------------
	-- #3 to #6: switching
	---------------------------------------------------------------------------
	test("Polish pass 28 #3: swapping between every M1 never fires both basics at full rate", function()
		-- a hero swapping after each M1 (every swap gap) for 10 s: the basics it gets off
		local function run(carry: boolean): number
			local book = Cooldowns.new()
			local basics = { "ZapBolt", "W5M1" }
			local cds = { A.ZapBolt.cd, A.W5M1.cd }
			local held, t, n, lastSwap = 1, 0, 0, -1
			while t < 10 do
				if Cooldowns.ready(book, basics[held], t, 0) then
					Cooldowns.start(book, basics[held], t, cds[held])
					n += 1
				end
				if t - lastSwap >= W.swap.gap then
					local nextHeld = 3 - held
					if carry then
						WeaponRules.swapBasic(book, basics[held], basics[nextHeld], t)
					end
					held, lastSwap = nextHeld, t
				end
				t += 0.05
			end
			return n
		end
		local before, after = run(false), run(true)
		local slow = 10 / math.max(A.ZapBolt.cd, A.W5M1.cd)
		local fast = 10 / math.min(A.ZapBolt.cd, A.W5M1.cd)
		if report then
			print(
				string.format(
					"  basics in 10 s swapping every %.2f s: before %d, after %d",
					W.swap.gap,
					before,
					after
				)
			)
		end
		check(before > fast + 2, "(before: more than either basic alone)")
		check(after <= fast + 1 and after >= slow - 1, "after: no faster than one basic")
		-- the pure rule
		local book = Cooldowns.new()
		Cooldowns.start(book, "A", 0, 0.5)
		check(math.abs(WeaponRules.swapBasic(book, "A", "B", 0.1) - 0.4) < 1e-6, "B waits out A's 0.4 s")
		check(WeaponRules.swapBasic(book, "A", "B", 0.6) == 0, "nothing left after it")
		check(has(WS, "WeaponRules.swapBasic(hero.cooldowns"), "the server")
		check(has(CC, "WeaponRules.swapBasic(book"), "the device")
	end)

	test("Polish pass 28 #4: swaps on the device stay under WeaponHold's rate limit", function()
		local row = Remotes.WeaponHold or (Remotes.list and Remotes.list.WeaponHold)
		check(row ~= nil, "WeaponHold row")
		if row then
			check(1 / W.swap.gap < row.rate, "the gap keeps a mashed key under the rate (no dropped swap)")
		end
		local hold = body(CC, "function CombatClient.hold(")
		check(string.find(hold, "Config.Weapons.swap.gap", 1, true) ~= nil, "CombatClient.hold keeps the gap")
		check(
			string.find(hold, "queuedSwap = which", 1, true) ~= nil,
			"a press inside it goes when the gap ends"
		)
	end)

	test("Polish pass 28 #5: a swap pressed through a wind-up waits for it", function()
		local hold = body(WS, "local function hold(")
		check(string.find(hold, "w.untilT > os.clock()", 1, true) ~= nil, "the server waits for hero.windup")
		check(string.find(hold, "CombatService.after(", 1, true) ~= nil, "and swaps when it lands")
		check(has(CC, "if now < windupUntil then"), "the device queues it too")
		check(has(CC, "windupUntil = now + eff.cast"), "from its own wind-up")
	end)

	test("Polish pass 28 #6: a new body's power-held state reaches the device", function()
		local init = body(WS, "function WeaponService.init()")
		check(string.find(init, 'if was == "weapon" then', 1, true) ~= nil, "Spawned re-sends HeroState")
		check(has(CC, 'State.hero.held = "power"'), "the device holds the power on a new body")
	end)

	---------------------------------------------------------------------------
	-- #7: ranged weapons on phones
	---------------------------------------------------------------------------
	test("Polish pass 28 #7: every ranged weapon move auto-aims to its range on touch", function()
		local TA = Config.Move.touch
		check(TA.autoAimFar >= TA.autoAimRange, "autoAimFar reaches past autoAimRange")
		check(TA.autoAimFarAngle < TA.autoAimAngle, "narrower past it")
		for _, id in W.playable do
			for _, key in { "M1", "Z", "X", "C", "V" } do
				local r = A["W" .. id .. key]
				if r and (r.shape == "bolt" or r.shape == "line") and r.range then
					check(r.range <= TA.autoAimFar, r.name .. " (" .. r.range .. ") inside the phone's reach")
				end
			end
		end
		check(has(CC, "math.max(TA.autoAimRange, TA.autoAimFar)"), "CombatClient.aim reads it")
	end)

	---------------------------------------------------------------------------
	-- #10 to #14: inside each family
	---------------------------------------------------------------------------
	test("Polish pass 28 #10: no weapon clearly worse or better than its family", function()
		local LO, HI = 0.86, 1.12
		-- (levels 5 and 40: the ends of pass 14's four; tests/polish_pass14_test.luau keeps the band at all four)
		local tbl = Sim.weaponTable(Config, { 5, 40 })
		for _, level in { 5, 40 } do
			local fams = {}
			for id, m in tbl[level] do
				local fam = W.list[id][2]
				fams[fam] = fams[fam] or {}
				table.insert(fams[fam], { id = id, d = math.sqrt(m.single * m.crowd) })
			end
			for fam, list in fams do
				local ds = {}
				for _, x in list do
					table.insert(ds, x.d)
				end
				local med = Sim.median(ds)
				for _, x in list do
					local k = x.d / med
					if report and (k < 0.92 or k > 1.08) then
						print(
							string.format(
								"  L%d %-8s %-16s %.2f of its family",
								level,
								fam,
								W.list[x.id][3],
								k
							)
						)
					end
					check(
						k >= LO and k <= HI,
						string.format("%s at %d: %.2f of the %s median", W.list[x.id][3], level, k, fam)
					)
				end
			end
		end
	end)

	---------------------------------------------------------------------------
	-- #15: every weapon move's feel and inputs
	---------------------------------------------------------------------------
	test(
		"Polish pass 28 #15: every weapon move has a cooldown, a look, a sound, a knock and a button",
		function()
			local F = Config.Fx
			local C = Config.Combat
			local n = 0
			for _, id in W.playable do
				local look = string.sub(FxPlan.weaponSet(F, id, W.list[id][2]), 8)
				local snd = Config.Audio.weapons[look]
				check(
					snd ~= nil and snd.cast ~= nil and snd.hit ~= nil,
					W.list[id][3] .. " swings and hits with a sound"
				)
				for _, key in { "M1", "Z", "X", "C", "V" } do
					local r = A["W" .. id .. key]
					check(r ~= nil, W.list[id][3] .. " " .. key)
					if r then
						n += 1
						check((r.cd or 0) > 0, r.name .. " has a cooldown")
						check(F.weaponSigs[r.sig] ~= nil, r.name .. " has its own look")
						if (r.coeff or 0) > 0 and r.shape ~= "buff" and not r.channel and not r.field then
							check(KnockRules.damaging(r), r.name .. " hits")
							check(KnockRules.kind(C.knock, r) ~= nil, r.name .. " throws robots by its kind")
						end
						if r.status and r.status ~= "pull" then
							check(r.statusDur ~= nil, r.name .. ": its " .. r.status .. " has a time")
						end
						if key ~= "M1" then
							check(M.skills[key] ~= nil, r.name .. ": Mastery opens it")
						end
					end
				end
			end
			check(n == 200, "the 40 weapons' 200 moves")
			-- every key reaches the kit on a keyboard, a pad and a touch screen (the same actions)
			for _, action in
				{ "Basic", "Skill1", "Skill2", "Skill3", "Skill4", "HoldPower", "HoldWeapon", "Swap" }
			do
				check(Config.Input.touch[action] ~= nil, action .. " has a touch route")
			end
		end
	)
	test("Polish pass 28 #16: Mastery's tail past V; one level rule everywhere", function()
		local T = M.tail
		check(T ~= nil and T.from == M.skills.V, "the tail starts at V")
		check(T.perLevel > M.perLevel, "its levels cost more")
		for _, key in { "X", "C", "V" } do
			check(
				WeaponRules.masteryPoints(Config, M.skills[key]) == M.skills[key] * M.perLevel,
				key .. " unchanged"
			)
		end
		check(
			WeaponRules.masteryPoints(Config, M.max) == T.from * M.perLevel + (M.max - T.from) * T.perLevel,
			"max's points"
		)
		local ok = true
		for p = 0, WeaponRules.masteryPoints(Config, M.max) + 500, 37 do
			local L = WeaponRules.masteryLevel(Config, p)
			ok = ok
				and L == AbilityRules.masteryLevel(Config, p)
				and p >= WeaponRules.masteryPoints(Config, L)
				and (L == M.max or p < WeaponRules.masteryPoints(Config, L + 1))
		end
		check(ok, "masteryLevel and masteryPoints agree at every point")
		local profile = { weapons = {}, weaponsOwned = {} }
		local level = WeaponRules.addMastery(Config, profile, 5, 10 ^ 7)
		check(level == M.max, "points stop at max")
		check(
			WeaponRules.state(profile, 5).mastery == WeaponRules.masteryPoints(Config, M.max),
			"capped at max's points"
		)
		check(
			has("src/shared/LongGoals.luau", "WeaponRules.masteryLevel(Config, pts)"),
			"the long goals read it"
		)
		check(has("src/shared/LabRules.luau", "AbilityRules.masteryPoints(Config, need)"), "the Test Lab too")
		for _, row in W.swingTrail.looks do
			check(row.level <= M.max, "the swing trail at Mastery " .. row.level .. " opens on the way")
		end
	end)
end
