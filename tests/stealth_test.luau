-- Stealth (nate, 2026-11-21: Mix, "Light stealth for everyone (robot sight cones, sneak takedowns) and Rogue gets
-- extra cloak and decoy tools"): sight cones, the dark and cover, awareness (unaware, suspicious, alerted, calls),
-- noise, distance aggro kept for loud heroes, the cloak, lures, takedown rules, the cloak's look per viewer (PvP
-- fairness), the quiet routes, the clips, the wiring, and the phone HUD (touch buttons on screen, tappable, clear
-- of the stick and the cluster). Called from tests/run.luau:
--   require("./stealth_test")({ test = test, check = check, Config = Config, placePath = placePath })
-- ONLY="Stealth" runs just these.

local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local S = Config.Stealth
	local StealthRules = require("../src/shared/StealthRules")
	local EnemySim = require("../src/shared/EnemySim")
	local Status = require("../src/shared/Status")
	local HeroAnim = require("../src/shared/HeroAnim")
	local PocketLayout = require("../src/shared/PocketLayout")
	local EnemyBuffer = require("../src/shared/EnemyBuffer")
	local Remotes = require("../src/shared/Remotes")

	local function has(path: string, needle: string): boolean
		return string.find(fs.readFile(path), needle, 1, true) ~= nil
	end

	-- a robot planted at the origin facing -Z (rooted: it neither walks nor turns away)
	local function planted(sim: any, kind: string, x: number?, z: number?): any
		local e = EnemySim.spawn(sim, kind, x or 0, 0, z or 0, 5)
		assert(e, "spawned " .. kind)
		e.yaw = 0
		Status.apply(e.status, "root", 1000, sim.now)
		return e
	end
	local function hero(id: number, x: number, z: number, quiet: boolean?, vis: number?): any
		return { id = id, x = x, y = 3, z = z, alive = true, quiet = quiet, vis = vis }
	end
	local function run(sim: any, heroes: { any }, seconds: number, from: number?): number
		local t = from or 0
		while t < (from or 0) + seconds do
			t += 0.1
			EnemySim.step(sim, t, heroes)
		end
		return t
	end
	local function events(sim: any, kind: string): { any }
		local out = {}
		for _, ev in EnemySim.drainEvents(sim) do
			if ev.k == kind then
				table.insert(out, ev)
			end
		end
		return out
	end

	test("Stealth: sight cones, the dark, shade, sneaking, the cloak and cover", function()
		local e = { x = 0, y = 3, z = 0, yaw = 0 }
		local front = StealthRules.sightRate(S, e, { x = 0, y = 3, z = -30 })
		check(front > 0, "a hero 30 studs in front is seen")
		check(StealthRules.sightRate(S, e, { x = 0, y = 3, z = 40 }) == 0, "one 40 studs behind is not")
		-- (polish pass 35) beside it, not in its back arc (StealthRules.inBackArc: a takedown's approach)
		local side = StealthRules.sightRate(S, e, { x = 12, y = 3, z = 2 })
		check(side > 0 and side < front, "very close beside is sensed slowly (peripheral)")
		check(StealthRules.sightRate(S, e, { x = 0, y = 3, z = 12 }) == 0, "and straight behind not at all")
		check(
			StealthRules.sightRate(S, e, { x = 0, y = 3, z = -60 }) > 0
				and StealthRules.sightRate(
						S,
						e,
						{ x = 0, y = 3, z = -60, vis = StealthRules.visibility(S, true) }
					)
					== 0,
			"sneaking shortens the cone"
		)
		check(StealthRules.sightRate(S, e, { x = 0, y = 3, z = -60 }, 1) == 0, "night shortens it")
		check(
			StealthRules.visibility(S, true, true) < StealthRules.visibility(S, true, false),
			"shade hides a sneaking hero further"
		)
		check(
			StealthRules.sightRate(S, e, { x = 0, y = 3, z = -4, cloak = true }) > 0
				and StealthRules.sightRate(S, e, { x = 0, y = 3, z = -10, cloak = true }) == 0,
			"a cloaked hero is only bumped into"
		)
		check(
			StealthRules.sightRate(S, e, { x = 0, y = 30, z = -15 }) == 0,
			"robots do not look up: a hero on a ledge above is unseen"
		)
		local wall = function(_x: number, z: number, _y: number): number
			return if z < -10 and z > -20 then 40 else 0
		end
		check(
			StealthRules.sightRate(S, e, { x = 0, y = 3, z = -30 }, 0, wall) == 0,
			"a building blocks the line"
		)
		check(StealthRules.sightRate(S, e, { x = 0, y = 3, z = -30 }, 0, function()
			return 0
		end) > 0, "open ground does not")
		check(StealthRules.darkness("night", 0.5) == 1 and StealthRules.darkness("day", 0.5) == 0, "darkness")
		local _, ny = StealthRules.sunDir(S, 12)
		local _, my = StealthRules.sunDir(S, 0)
		check(ny > 0.3 and my <= 0, "the sun is up at noon and down at midnight")
	end)

	test("Stealth: shade from buildings toward the sun, roofs overhead, the night", function()
		local tower = function(x: number, _z: number, _y: number): number
			return if x > 2 and x < 20 then 60 else 0
		end
		local flat = function(): number
			return 0
		end
		check(StealthRules.shaded(S, tower, 0, 3, 0, 0.6, 0.6, 0), "a tower toward the sun shades you")
		check(not StealthRules.shaded(S, flat, 0, 3, 0, 0.6, 0.6, 0), "open ground in the sun does not")
		check(StealthRules.shaded(S, flat, 0, 3, 0, 0.6, 0.6, 0, 20), "a roof overhead does")
		check(StealthRules.shaded(S, flat, 0, 3, 0, 0.6, -0.2, 0), "the night does")
	end)

	test("Stealth: quiet heroes must be seen; loud heroes are still found by distance", function()
		local sim = EnemySim.new(Config)
		local e = planted(sim, "BruteBot")
		-- a quiet hero 15 studs behind it, for 3 s: never targeted
		run(sim, { hero(1, 0, 15, true, StealthRules.visibility(S, true)) }, 3)
		check(e.target == nil, "a sneaking hero behind a robot is not noticed")
		check(e.aware == EnemySim.UNAWARE, "it stays unaware")
		-- the same hero loud (not sneaking): distance aggro as before
		local sim2 = EnemySim.new(Config)
		local e2 = planted(sim2, "BruteBot")
		run(sim2, { hero(1, 0, 15) }, 0.5)
		check(e2.target == 1, "a loud hero behind it is noticed by distance (combat flow unchanged)")
		check(e2.aware == EnemySim.ALERTED, "and it is alerted")
		local alerts = events(sim2, "aware")
		check(#alerts >= 1 and alerts[#alerts].lvl == 2, "the '!' event goes out")
	end)

	test("Stealth: suspicion rises in the cone, '?' then '!', and it calls the robots near it", function()
		local sim = EnemySim.new(Config)
		local e = planted(sim, "BruteBot")
		local friend = planted(sim, "BruteBot", 30, 30) -- behind and to the side: it cannot see the hero
		friend.yaw = math.pi
		local h = hero(7, 0, -25, true, StealthRules.visibility(S, true, false))
		local t = run(sim, { h }, 0.3)
		check(e.aware == EnemySim.SUSPICIOUS or e.sus > 0, "a quiet hero in the cone raises suspicion")
		t = run(sim, { h }, 3, t)
		check(e.target == 7, "seen long enough, it is alerted and fights")
		check(friend.aware == EnemySim.ALERTED and friend.susHero == 7, "it called the robot near it")
		run(sim, { h }, 0.5, t)
		check(friend.target == 7, "the called robot goes after the same hero")
		local lv = {}
		for _, ev in events(sim, "aware") do
			lv[ev.lvl] = true
		end
		check(lv[1] and lv[2], "both '?' and '!' events")
		-- the wire carries the suspicious flag
		local sim3 = EnemySim.new(Config)
		local r = planted(sim3, "BruteBot")
		r.aware, r.sus = EnemySim.SUSPICIOUS, 0.5
		r.lookX, r.lookZ, r.lookUntil = 0, -30, 99
		EnemySim.step(sim3, 0.1, {})
		check(bit32.band(r.extra, EnemySim.EXTRA.sus) ~= 0, "EXTRA.sus is set on a suspicious robot")
		local b = EnemyBuffer.encodeFor(1, 0, sim3.enemies, 0, 0, 0, 500, 10, nil)
		local _, _, rows = EnemyBuffer.decode(b)
		check(rows[1] and bit32.band(rows[1].extra, 128) ~= 0, "and reaches the device")
	end)

	test("Stealth: noise, the meter, searching, lures and the cloak", function()
		local sim = EnemySim.new(Config)
		local e = planted(sim, "BruteBot")
		check(EnemySim.noise(sim, 0, 3, 10, S.noise.takedown, 3, nil, nil) == 1, "a thud is heard")
		check(e.aware == EnemySim.SUSPICIOUS and e.lookZ == 10, "it turns to look, never alerted by it")
		local sus, alerted = EnemySim.awareOf(sim, 3)
		check(sus > 0 and not alerted, "the meter reads watched")
		EnemySim.noise(sim, 0, 3, 5, S.noise.cast, 3, nil, S.noise.alert)
		check(e.aware == EnemySim.ALERTED, "a cast right by it alerts it")
		local _, a2 = EnemySim.awareOf(sim, 3)
		check(a2, "the meter reads seen")
		-- another phase's noise is never heard (private runs)
		local sim2 = EnemySim.new(Config)
		local o = planted(sim2, "BruteBot")
		EnemySim.noise(sim2, 0, 3, 5, 50, 3, -77, S.noise.alert)
		check(o.aware == EnemySim.UNAWARE, "a private run's noise stays in it")
		-- a Rogue's decoy with a lure draws a robot from past its aggro
		local sim3 = EnemySim.new(Config)
		local r = planted(sim3, "BruteBot")
		local far = Config.Enemies.BruteBot.aggro + 20
		check(S.rogue.lure > far, "the lure reaches past a Brute's aggro")
		run(sim3, { { id = -1, x = 0, y = 3, z = -far, alive = true } }, 0.3)
		check(r.target == nil, "a plain decoy that far is ignored")
		run(sim3, { { id = -1, x = 0, y = 3, z = -far, alive = true, lure = S.rogue.lure } }, 0.3, 1)
		check(r.target == -1, "a lure decoy draws it")
		-- the cloak: a robot on a cloaked hero loses it past a bump and searches
		local sim4 = EnemySim.new(Config)
		local c = planted(sim4, "BruteBot")
		local t = run(sim4, { hero(9, 0, -20) }, 0.3)
		check(c.target == 9, "it fights the hero")
		run(
			sim4,
			{ { id = 9, x = 0, y = 3, z = -20, alive = true, quiet = true, cloak = true, vis = 0.08 } },
			0.5,
			t
		)
		check(c.target ~= 9 and c.aware == EnemySim.SUSPICIOUS, "cloaked, it is lost and searched for")
	end)

	test("Stealth: takedowns from behind or above, big damage, never bosses", function()
		local e = { x = 0, y = 3, z = 0, yaw = 0, aware = 0, cfg = Config.Enemies.BruteBot }
		check((StealthRules.canTakedown(S, 0, 3, 5, e)), "from behind in reach")
		local ok, why = StealthRules.canTakedown(S, 0, 3, -5, e)
		check(not ok and why == "front", "never from the front")
		check(not (StealthRules.canTakedown(S, 0, 3, 12, e)), "never out of reach")
		local okA, how = StealthRules.canTakedown(S, 3, 12, -3, e)
		check(okA and how == "above", "from above (a ledge or a roof), any side")
		check(
			not (StealthRules.canTakedown(S, 0, 3, 5, { x = 0, y = 3, z = 0, yaw = 0, aware = 2 })),
			"never an alerted one"
		)
		check(
			not (StealthRules.canTakedown(S, 0, 3, 5, { x = 0, y = 3, z = 0, yaw = 0, target = 4 })),
			"never one fighting"
		)
		local boss = nil
		for _, row in Config.Enemies do
			if type(row) == "table" and row.miniBoss then
				boss = row
				break
			end
		end
		check(boss ~= nil, "a mini-boss row exists")
		check(
			not (StealthRules.canTakedown(S, 0, 3, 5, { x = 0, y = 3, z = 0, yaw = 0, cfg = boss })),
			"no mini-boss"
		)
		check(StealthRules.takedownShare(S, boss, true) == nil, "a mini-boss takes no takedown damage")
		check(StealthRules.takedownShare(S, Config.Enemies.BruteBot) >= 1, "a normal robot goes down at once")
		local elite = nil
		for _, row in Config.Enemies do
			if type(row) == "table" and row.elite and not row.miniBoss then
				elite = row
				break
			end
		end
		check(elite ~= nil, "an elite row exists")
		local share = StealthRules.takedownShare(S, elite) :: number
		local rogue = StealthRules.takedownShare(S, elite, true) :: number
		check(share > 0.25 and share < 1 and rogue > share, "elites lose a big chunk, more to a Rogue")
		check(S.takedown.beat > 0.3 and S.takedown.beat < 1, "a short cinematic beat")
		-- the EnemySim side: a takedown-sized hit from behind kills a normal robot through its guard and shield
		local sim = EnemySim.new(Config)
		local r = planted(sim, "BruteBot")
		local killed = EnemySim.damage(sim, r.id, r.health / (1 - (r.cfg.mitigation or 0)) + 1, 1, 0, 5)
		check(killed, "the blow downs it")
	end)

	test("Stealth: the cloak's look is fair in PvP", function()
		local C = S.rogue.cloak
		local near = StealthRules.cloakAlpha(S, { enemy = true, dist = C.shimmer - 1 })
		local far = StealthRules.cloakAlpha(S, { enemy = true, dist = C.shimmer + 50 })
		check(near < far and near <= 0.7, "a flagged enemy close by sees a clear shimmer")
		check(far < 1, "and never quite nothing further off")
		check(StealthRules.cloakAlpha(S, { self = true }) < 0.7, "you see yourself")
		check(StealthRules.cloakAlpha(S, { ally = true }) < 0.7, "and your squad sees you")
		check(
			StealthRules.cloakTime(S, true) < StealthRules.cloakTime(S, false),
			"a flagged hero's cloak is shorter"
		)
		check(has("src/server/Services/StealthService.luau", "lastDamaged"), "a hit breaks the cloak")
		check(
			has("src/server/Services/StealthService.luau", 'uncloak(hero, "attack")'),
			"an attack breaks it"
		)
		check(has("src/client/Ui/Plates.luau", "Cloaked"), "a cloaked hero's plate shows only to its squad")
	end)

	test("Stealth: quiet routes on two missions, optional, with a bonus", function()
		local quiet = {}
		for _, m in Config.Story.missions do
			for _, side in { "hero", "villain" } do
				for _, st in m[side] or {} do
					if st.quiet then
						check(S.quiet.routes[st.quiet] ~= nil, "route " .. st.quiet .. " is defined")
						quiet[m.id] = st.quiet
					end
				end
			end
		end
		local n = 0
		for _ in quiet do
			n += 1
		end
		check(n >= 2, "at least two missions have a quiet route")
		check(quiet.Safehouse == "gauntlet" and quiet.TheLine == "alarms", "the Safehouse and The Line")
		check(S.quiet.bonus.credits > 0 and S.quiet.bonus.renown > 0, "a small bonus")
		local idx = PocketLayout.subwayIndex(Config) + 1
		for layout, route in { dungeon = "gauntlet", factory = "alarms" } do
			local l = PocketLayout.build(Config, idx, layout)
			local def = S.quiet.routes[route]
			local spots = StealthRules.routeSpots(def, l)
			check(#spots == #l.lists[def.list], layout .. ": a pool beside every " .. def.list)
			for i, sp in spots do
				local p = l.lists[def.list][i]
				check(StealthRules.inSpots(spots, sp[1], sp[3]), layout .. ": a pool holds its own centre")
				check(
					not StealthRules.inSpots({ sp }, p[1] + 60, p[3] + 60),
					layout .. ": far off is outside"
				)
			end
		end
		check(
			has("src/server/Services/MissionService.luau", "function MissionService.stepFor"),
			"the step accessor"
		)
	end)

	test("Stealth: the clips, keys, touch buttons, remotes, juice and wiring", function()
		for _, clip in { "sneakIdle", "sneakWalk", "takedown", "takedownDrop", "cloakOn" } do
			check(HeroAnim.CLIPS[clip] ~= nil, clip .. " is a clip")
			local pose = HeroAnim.sample(clip, 0.3)
			check(pose ~= nil, clip .. " samples")
		end
		check(HeroAnim.CLIPS.takedown.dur > S.takedown.beat, "the blow lands inside the clip")
		for _, r in { "StealthSneak", "StealthCloak", "StealthTakedown" } do
			check(Remotes[r] and Remotes[r].dir == "C2S" and Remotes[r].rate ~= nil, r .. " is rate-held")
		end
		check(Remotes.StealthState and Remotes.StealthEvent, "the state and event remotes")
		local IC = "src/client/Controllers/InputController.luau"
		check(
			has(IC, '[Enum.KeyCode.CapsLock] = "Sneak"') and has(IC, '[Enum.KeyCode.Four] = "Cloak"'),
			"PC keys"
		)
		check(has(IC, "Config.Stealth.keys.padHold"), "the gamepad's L3 hold")
		local binds = {}
		for _, b in Config.Settings.binds do
			binds[b.action] = b.key
		end
		check(binds.Sneak == "CapsLock" and binds.Cloak == "Four", "both are rebindable")
		local HUD = "src/client/Ui/StealthHud.luau"
		for _, name in { "SneakButton", "CloakButton", "TakedownButton", "StealthMeter", "StealthHint" } do
			check(has(HUD, '"' .. name .. '"'), name .. " exists")
		end
		local rows = {}
		for _, row in Config.Audio.juice do
			rows[row.id] = row.visual
		end
		for _, id in { "takedown", "cloak", "spotted", "ghostRun" } do
			check(rows[id] == "StealthFx" and Config.Audio.sounds[id] ~= nil, id .. " juice row and sound")
		end
		check(has("src/server/init.server.luau", 'boot("StealthService"'), "the server boots it")
		for _, m in { "StealthClient.init()", "StealthFx.init()", "StealthHud.init()" } do
			check(has("src/client/init.client.luau", m), m)
		end
		check(has("src/client/Controllers/HeroAnimator.luau", '"Sneaking"'), "every device sees the crouch")
		check(
			has("src/server/Services/CombatService.luau", "hero.quiet == true"),
			"Opening crits from stealth"
		)
		for _, f in { "CombatService", "MoveActService", "GearService" } do
			check(
				has("src/server/Services/" .. f .. ".luau", "EnemyService.soloKey(hero), hero)"),
				f .. " decoys lure"
			)
		end
	end)

	test(
		"Stealth: phone HUD: SNEAK, CLOAK and TAKEDOWN on screen, tappable, clear of the stick and cluster",
		function()
			if not T.placePath then
				return
			end
			local roblox = require("@lune/roblox")
			local UiSim = require("./uisim")
			local trees = UiSim.load(roblox.deserializePlace(fs.readFile(T.placePath)))
			local P = Config.Ui.phone
			for _, d in
				{
					{
						name = "iPhone SE",
						w = 667,
						h = 375,
						top = 58,
						left = 0,
						right = 0,
						bottom = 0,
						touch = true,
					},
					{
						name = "Android 640",
						w = 640,
						h = 360,
						top = 58,
						left = 0,
						right = 0,
						bottom = 0,
						touch = true,
					},
					{
						name = "iPad",
						w = 1024,
						h = 768,
						top = 58,
						left = 0,
						right = 0,
						bottom = 0,
						touch = true,
					},
				}
			do
				local sim = UiSim.new(trees, d)
				sim:run("InputController", sim:require("Client.Controllers.InputController").init)
				local okHud = sim:run("Hud", sim:require("Client.Ui.Hud").init)
				local okS = sim:run("StealthHud", sim:require("Client.Ui.StealthHud").init)
				check(okHud and okS, d.name .. ": the HUD and StealthHud start")
				local g = sim.playerGui:FindFirstChild("Stealth")
				check(g ~= nil, d.name .. ": the Stealth screen")
				if g then
					for _, name in { "SneakButton", "CloakButton", "TakedownButton" } do
						local b = g:FindFirstChild(name)
						if b then
							b.Visible = true
						end
					end
					for _, issue in
						sim:issues({
							minTap = P.minTap,
							minText = P.minText,
							safe = true,
							textOverlap = true,
							thumb = { 0, 1 / 3, 0.4, 1 },
						})
					do
						check(false, d.name .. " stealth HUD: " .. issue)
					end
				end
			end
		end
	)
end
