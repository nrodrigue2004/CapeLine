-- The fortieth polish pass (2026-11-27): the HQ and the safehouses as places a player comes back to (HqRules, HqService,
-- SafehouseService, Travel, BeaconService, VisitService, Config.Hq: the two HQs, terminals, where loadouts may change,
-- the training dummies and the boss sim, drones, the Trophy Wall, statues, Legacy, fast travel and beacons). No new
-- feature, no save change (ProfileSchema untouched). #0 is a small pure measure of each station and the trips round the
-- HQs: what each HQ level opens and costs against a typical hero's income at levels 10, 25 and 40 (EconomySim's full
-- model), what the training meter reads against the true damage a second (before and after), the boss sim against a
-- real world boss, and the trips from each HQ door. The rest are focused checks on each fix: pure rules in Lune, the
-- source where only Studio can. The list is notes/Polish Pass.md ("Fortieth pass"); the Studio checks are notes/Tasks.md
-- 3450-3499. Called from tests/run.luau:
--   require("./polish_pass40_test")({ test = test, check = check, Config = Config, world = world })
-- ONLY="Polish pass 40" runs just these; HQ_REPORT=1 prints the tables.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local HqRules = require("../src/shared/HqRules")
	local Travel = require("../src/shared/Travel")
	local BossMath = require("../src/shared/BossMath")
	local EconomySim = require("../src/shared/EconomySim")
	local MoveRanks = require("../src/shared/MoveRanks")
	local FlowPlan = require("../src/shared/FlowPlan")
	local ProfileSchema = require("../src/shared/ProfileSchema")
	local WorldMap = require("../src/shared/WorldMap")
	local Sim = require("./balance_sim")
	local REPORT = process.env.HQ_REPORT == "1"
	local H = Config.Hq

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
	-- the text of one function in a file, from its header to the next top-level `end`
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
	local HQ = SV .. "HqService.luau"
	local SH = SV .. "SafehouseService.luau"
	local AB = SV .. "AbilityService.luau"
	local WS = SV .. "WeaponService.luau"
	local VS = SV .. "VisitService.luau"
	local MS = SV .. "MissionService.luau"
	local OS = SV .. "OpeningService.luau"
	local HS = SV .. "HallService.luau"
	local world = T.world or WorldMap.build(Config, 202647)
	local RUN = Config.Move.run.speed

	-- the training meter before this pass: the span from the oldest hit still in the window, and a packet only when the
	-- total moved (so the device kept the last reading once the hits stopped)
	local function oldMeter(hits: { { number } }, now: number, window: number): number
		while #hits > 0 and hits[1][1] < now - window do
			table.remove(hits, 1)
		end
		local sum = 0
		for _, h in hits do
			sum += h[2]
		end
		local span = if #hits > 0 then math.max(1, math.min(window, now - hits[1][1])) else 1
		return math.floor(sum / span + 0.5)
	end
	-- a fight at the dummies: one hit of `amount` every `every` s for `secs` s (an opener first, if given), read at the
	-- server's 2 Hz; returns the mean old and new readings from 20 s in (a long fight), the true damage a second there,
	-- the first second's readings, and what each shows 12 s after the last hit
	local function fight(every: number, amount: number, secs: number, opener: number?): { [string]: number }
		local window = H.dummy.window
		local oldHits, newHits = {}, {}
		local streak: number? = nil
		local nextHit, total, sentTotal, shownOld = 0.05, 0, -1, 0
		local sumOld, sumNew, n = 0, 0, 0
		local firstOld, firstNew = -1, -1
		local t = 0
		local stopAt = secs
		local newAfter, oldAfter = 0, 0
		while t < secs + 12.01 do
			t = math.floor((t + 0.05) * 100 + 0.5) / 100
			while nextHit <= t and nextHit <= stopAt do
				local a = amount
				if opener and nextHit < 0.1 then
					a += opener
				end
				table.insert(oldHits, { nextHit, a })
				streak = HqRules.meterAdd(newHits, streak, nextHit, a, window)
				total += a
				nextHit += every
			end
			if math.abs(t * 2 - math.floor(t * 2 + 0.5)) < 1e-6 then -- a 2 Hz tick
				local o = oldMeter(oldHits, t, window)
				local d
				d, streak = HqRules.meter(newHits, t, window, streak)
				if total ~= sentTotal then
					sentTotal = total
					shownOld = o -- the old rule: a packet only when the total moved
				end
				if firstOld < 0 and t >= 1 then
					firstOld, firstNew = shownOld, d
				end
				if t >= 20 and t <= stopAt then
					sumOld += shownOld
					sumNew += d
					n += 1
				end
				oldAfter, newAfter = shownOld, d
			end
		end
		local truth = amount / every
		return {
			truth = truth,
			old = sumOld / math.max(1, n),
			new = sumNew / math.max(1, n),
			firstOld = firstOld,
			firstNew = firstNew,
			oldAfter = oldAfter,
			newAfter = newAfter,
		}
	end
	local CADENCES = {
		{ "a fast basic (every 0.4 s)", 0.4, 120 },
		{ "a skill rotation (every 1.2 s)", 1.2, 900 },
		{ "a heavy hitter (every 2 s)", 2.0, 2400 },
		{ "a super opener, then 1.2 s", 1.2, 900, 12000 },
	}

	---------------------------------------------------------------------------
	-- #0 the measure
	---------------------------------------------------------------------------
	test(
		"Polish pass 40 #0: what each HQ station gives, its cost against income, the meter, the trips",
		function()
			-- (a) each HQ level: what it opens, its cost, and the hours of a typical hero's Credits it takes at 10, 25, 40
			local econ = EconomySim.run(Config, 200, 80, 4040, { full = true })
			local perHour = {}
			for _, L in { 10, 25, 40 } do
				perHour[L] = (econ.creditsPer30At[L] or 0) * 2
				check(perHour[L] > 0, "income measured at level " .. L)
			end
			local rows = {}
			local cum = 0
			for lv = 1, HqRules.MAX_LEVEL do
				local cost = if lv == 1 then 0 else HqRules.upgradeCost(Config, lv - 1) :: number
				cum += cost
				table.insert(rows, {
					lv = lv,
					cost = cost,
					cum = cum,
					looks = HqRules.mannequins(Config, lv),
					dummies = HqRules.dummies(Config, lv),
					sim = HqRules.bossSim(Config, lv),
					trophies = HqRules.trophySlots(Config, lv),
					mvp = HqRules.mvpCards(Config, lv),
					drones = HqRules.dronePerMinute(Config, lv),
					haul = HqRules.drones(Config, lv, 86400),
				})
			end
			check(rows[3].sim and rows[3].dummies == 4, "level 3 opens the boss sim and 4 dummies")
			check(
				rows[6].haul == 4800 and rows[5].haul == 960,
				"a day away: 960 Credits at level 5, 4,800 at 6"
			)
			-- the drones' payback in days of one 8-hour absence a day (what level 5 and 6 add for their cost)
			local pay5 = rows[5].cost / rows[5].haul
			local pay6 = rows[6].cost / (rows[6].haul - rows[5].haul)
			check(
				pay5 > 20 and pay6 > 10,
				"the drones pay back slowly (NATE TO TUNE: " .. pay5 .. ", " .. pay6 .. " days)"
			)

			-- (b) the training meter against the true damage a second
			local meters = {}
			for _, c in CADENCES do
				local r = fight(c[2], c[3], 60, c[4])
				r.name = c[1]
				table.insert(meters, r)
				check(
					math.abs(r.new / r.truth - 1) < 0.06,
					c[1] .. ": the meter reads the truth (" .. r.new .. ")"
				)
				check(r.newAfter == 0, c[1] .. ": back to 0 once the hits stop")
				check(r.oldAfter > 0, c[1] .. ": before, the last reading stayed")
			end
			check(meters[3].old / meters[3].truth > 1.08, "before: a heavy hitter read high for good")

			-- (c) the boss sim against a real world boss
			local sims = {}
			for _, L in { 10, 20, 30, 40 } do
				local dps, hp = Sim.typical(Config, L)
				local simHp = HqRules.bossSimHp(Config, L)
				local real = BossMath.maxHp(Config, 1, L, 0)
				local big = (Config.Boss.scale.dmgBase + Config.Boss.scale.dmgPerLevel * L) * 2
				table.insert(sims, {
					L = L,
					simHp = simHp,
					simSecs = simHp / (dps * 0.85),
					real = real,
					realSecs = real / (dps * 0.85),
					slamOld = 0.10,
					slamNew = HqRules.bossSimSlam(Config, L) / hp,
					big = big / hp,
				})
			end

			-- (d) the trips round the HQ doors (flat studs at a run of 20; a fast travel is the 3 s flight plus the walk from
			-- the beacon nearest the goal, every beacon found)
			local doors = {}
			local hd = HqRules.heroDoor(Config, world) :: any
			local fd = world.spots.foundryDoor
			local goals = {}
			for id in Config.Boss.bosses do
				local x, _, z = WorldMap.bossArena(Config, world, id)
				if x and z then
					table.insert(goals, { id, x, z })
				end
			end
			for _, lm in world.landmarks do
				if lm.id == "CometCrater" then
					table.insert(goals, { "the Crater", lm.centre.x, lm.centre.z })
				end
			end
			check(#goals >= 5, "boss arenas and the Crater found (" .. #goals .. ")")
			for _, d in { { "The Safehouse (Vigil)", hd.x, hd.z }, { "The Foundry (Syndicate)", fd.x, fd.z } } do
				local bestS, bestSD = nil, math.huge
				for _, s in world.safehouses do
					local dist = math.sqrt((s.x - d[2]) ^ 2 + (s.z - d[3]) ^ 2)
					if dist < bestSD then
						bestS, bestSD = s, dist
					end
				end
				local bestB, bestBD = nil, math.huge
				for _, b in world.beacons do
					local dist = math.sqrt((b.x - d[2]) ^ 2 + (b.z - d[3]) ^ 2)
					if dist < bestBD then
						bestB, bestBD = b, dist
					end
				end
				local runs, trips = {}, {}
				for _, g in goals do
					local direct = math.sqrt((g[2] - d[2]) ^ 2 + (g[3] - d[3]) ^ 2) / RUN
					local near = math.huge
					for _, b in world.beacons do
						near = math.min(near, math.sqrt((b.x - g[2]) ^ 2 + (b.z - g[3]) ^ 2))
					end
					table.insert(runs, direct)
					table.insert(trips, math.min(direct, Config.World.beacon.travelTime + near / RUN))
				end
				table.sort(runs)
				table.sort(trips)
				table.insert(doors, {
					name = d[1],
					safe = bestS.name,
					safeD = bestSD,
					beacon = bestB.name,
					beaconD = bestBD,
					beaconY = bestB.y,
					runMid = runs[math.ceil(#runs / 2)],
					tripMid = trips[math.ceil(#trips / 2)],
					tripMax = trips[#trips],
				})
				check(bestSD < 300, d[1] .. ": a safehouse within 300 studs of the door")
			end

			if REPORT then
				print(
					"\nPass 40, each HQ level (income: a typical hero's Credits an hour, EconomySim full model):"
				)
				print(
					string.format(
						"  income an hour: level 10 %d, level 25 %d, level 40 %d",
						perHour[10],
						perHour[25],
						perHour[40]
					)
				)
				print(
					"  level | cost | total | hours at 10 / 25 / 40 | looks dummies sim trophies mvp drones/min | haul a day"
				)
				for _, r in rows do
					print(
						string.format(
							"  %d | %6d | %6d | %4.1f / %4.1f / %4.1f | %d %d %s %2d %s %2d | %d",
							r.lv,
							r.cost,
							r.cum,
							r.cost / perHour[10],
							r.cost / perHour[25],
							r.cost / perHour[40],
							r.looks,
							r.dummies,
							if r.sim then "yes" else "no",
							r.trophies,
							if r.mvp then "yes" else "no",
							r.drones,
							r.haul
						)
					)
				end
				print(
					string.format(
						"  drone payback: level 5 %.0f days, level 6 %.0f days (one 8 h absence a day)",
						pay5,
						pay6
					)
				)
				print(
					"\nPass 40, the training meter (mean reading from 20 s on; first second; 12 s after the last hit):"
				)
				for _, r in meters do
					print(
						string.format(
							"  %s: truth %d | old %d (%+.0f%%) > new %d (%+.0f%%) | first s %d > %d | after %d > %d",
							r.name,
							r.truth,
							r.old,
							(r.old / r.truth - 1) * 100,
							r.new,
							(r.new / r.truth - 1) * 100,
							r.firstOld,
							r.firstNew,
							r.oldAfter,
							r.newAfter
						)
					)
				end
				print("\nPass 40, the boss sim against a real world boss (a typical hero at 85% uptime):")
				for _, s in sims do
					print(
						string.format(
							"  level %d | sim %d HP %.0f s | a solo world boss %d HP %.0f s | slam %.0f%% > %.0f%% of health (a boss's big hit %.0f%%)",
							s.L,
							s.simHp,
							s.simSecs,
							s.real,
							s.realSecs,
							s.slamOld * 100,
							s.slamNew * 100,
							s.big * 100
						)
					)
				end
				print("\nPass 40, the trips from each HQ door (seconds at a run of 20):")
				for _, d in doors do
					print(
						string.format(
							"  %s | safehouse %s %d studs (%.0f s) | beacon %s %d studs flat, at y %d | boss arenas and the Crater: run %.0f s median, fast travel %.0f s median, %.0f s worst",
							d.name,
							d.safe,
							d.safeD,
							d.safeD / RUN,
							d.beacon,
							d.beaconD,
							d.beaconY,
							d.runMid,
							d.tripMid,
							d.tripMax
						)
					)
				end
			end
		end
	)

	---------------------------------------------------------------------------
	-- #1 #2 getting in mid-fight
	---------------------------------------------------------------------------
	test("Polish pass 40 #1 #2: the HQ door and a visit wait out a fight with robots or a boss", function()
		local enter = body(HQ, "function HqService.enter(")
		check(
			string.find(enter, "FlagService.inPvpCombat(hero) or HeroService.inCombat(hero)", 1, true) ~= nil,
			"the door: not mid-fight (was PvP only)"
		)
		check(string.find(enter, 'return false, "combat"', 1, true) ~= nil, "refused with the combat reason")
		check(has("src/client/Ui/Toasts.luau", 'combat = "Not during a fight"'), "the toast says why")
		local free = body(VS, "local function free(")
		check(
			string.find(free, "not SafehouseService.fighting(hero)", 1, true) ~= nil,
			"a visit: not mid-fight"
		)
		check(
			string.find(free, "not FlagService.inPvpCombat(hero)", 1, true) ~= nil,
			"nor in a PvP fight (kept)"
		)
		-- fast travel and missions already had the rule (Travel.canGo, MissionService.enter)
		local ok, why =
			Travel.canGo({ beacons = 0, inCombat = true, traveling = false, readyAt = 0, now = 1 })
		check(not ok and why == "combat", "fast travel: not mid-fight (the rule the door now shares)")
	end)

	---------------------------------------------------------------------------
	-- #3 #4 where and when a loadout may change
	---------------------------------------------------------------------------
	test(
		"Polish pass 40 #3 #4: the HQ's practice is no fight; moves and weapons wait out a fight like skills",
		function()
			local f = body(SH, "function SafehouseService.fighting(")
			check(
				string.find(f, 'return hero.scene ~= "hq" and HeroService.inCombat(hero)', 1, true) ~= nil,
				"a fight, except in the HQ"
			)
			local respec = body(AB, "function AbilityService.respec(")
			local swap = body(AB, "function AbilityService.setLoadout(")
			check(string.find(respec, "SafehouseService.fighting(hero)", 1, true) ~= nil, "respec reads it")
			check(
				string.find(swap, "SafehouseService.fighting(hero)", 1, true) ~= nil,
				"a skill swap reads it"
			)
			check(
				not has(AB, "HeroService.inCombat(hero)"),
				"no swap rule reads the plain fight check any more"
			)
			check(
				has(AB, "local canSwap = SafehouseService.canSwap(hero) and not fighting")
					and has(AB, 'if not ok and reason == "safehouse" and fighting then'),
				"a move swap waits out a fight (and says so)"
			)
			local carry = body(WS, "local function carry(")
			check(
				string.find(carry, "if SafehouseService.fighting(hero) then", 1, true) ~= nil
					and string.find(carry, '"carry", false, "combat"', 1, true) ~= nil,
				"carrying another weapon waits out a fight"
			)
			check(
				string.find(carry, "atRack(hero)", 1, true) ~= nil,
				"and still needs a rack (a safehouse, the HQ, the Hall)"
			)
			-- the rule as MoveRanks reads it: a rank's first pick is free anywhere, a swap needs canSwap (now also out of a fight)
			local base = Config.Move
			local pick = base.mobilityOrder[1]
			local ranks = table.create(#base.mobilityOrder, 0)
			ranks[1] = 5
			local fresh = MoveRanks.canChoose(base, ranks, {}, pick, 3, 1, false)
			check(fresh == true, "the first pick of a rank: anywhere, any time")
			local moves = MoveRanks.withChoice(base, {}, pick, 3, 1)
			local ok, why = MoveRanks.canChoose(base, ranks, moves, pick, 3, 2, false)
			check(not ok and why == "safehouse", "a swap needs canSwap (false mid-fight now)")
			check(
				has("src/client/Ui/HqHud.luau", 'row("POWERS (try a new loadout)"'),
				"the training room's POWERS row (the swap it opens no longer waits 5 s after a test)"
			)
		end
	)

	---------------------------------------------------------------------------
	-- #5 the HQs' safe areas
	---------------------------------------------------------------------------
	test(
		"Polish pass 40 #5: the Hero Hall's safe area ends over the tower's top; the Foundry's is the Syndicate's",
		function()
			local bt = world.downtown.beacon
			local fd = world.spots.foundryDoor
			local A = H.safeArea
			local function old(x: number, z: number): boolean
				for _, p in { { x = bt.x, z = bt.z }, fd } do
					if p and (p.x - x) ^ 2 + (p.z - z) ^ 2 <= 80 * 80 then
						return true
					end
				end
				return false
			end
			local top = (bt.y or 0) + bt.h
			local cases = {
				-- { what, side, x, y, z, safe before, safe now }
				{ "the plaza, a hero", "hero", bt.x + 30, 1, bt.z, true, true },
				{ "the plaza, a villain", "villain", bt.x + 30, 1, bt.z, true, true },
				{ "the Hall's roof deck", "hero", bt.x, top + 2, bt.z, true, true },
				{
					"a flier far over the tower",
					"villain",
					bt.x + 10,
					top + A.above + 200,
					bt.z,
					true,
					false,
				},
				{ "a flier at 2,000 over the plaza", "hero", bt.x - 40, 2000, bt.z, true, false },
				{ "the Foundry door, a villain", "villain", fd.x + 10, fd.y + 2, fd.z, true, true },
				{ "the Foundry door, a Vigil hero", "hero", fd.x + 10, fd.y + 2, fd.z, true, false },
				{
					"over the Foundry door, a villain",
					"villain",
					fd.x,
					fd.y + A.doorRise + 50,
					fd.z,
					true,
					false,
				},
				{ "a street 200 studs off", "villain", fd.x + 200, fd.y, fd.z, false, false },
			}
			local hd = HqRules.heroDoor(Config, world) :: any
			table.insert(cases, { "the Vigil's stairwell, a hero", "hero", hd.x, 2, hd.z, true, true })
			if REPORT then
				print(
					"\nPass 40, the HQs' safe areas (PvP-free, loadout swaps, no wrecking), before > after:"
				)
			end
			for _, c in cases do
				local before = old(c[3], c[5])
				local now = HqRules.safeAt(Config, world, c[2], c[3], c[4], c[5])
				check(before == c[6], c[1] .. ": before")
				check(now == c[7], c[1] .. ": now")
				if REPORT then
					print(string.format("  %s: %s > %s", c[1], tostring(before), tostring(now)))
				end
			end
			check(
				has(SH, "HqRules.safeAt(Config, CityBuilder.world, hero.side, pos.X, pos.Y, pos.Z)"),
				"SafehouseService.near reads it (FlagService.safe, swaps, the rack)"
			)
			check(not has(SH, "80 * 80"), "the old flat circles are gone")
		end
	)

	---------------------------------------------------------------------------
	-- #6 story replays from the HQ
	---------------------------------------------------------------------------
	test("Polish pass 40 #6: the command table's story and prologue replays start from the HQ", function()
		check(
			has("src/client/Ui/HqHud.luau", "JOURNAL (story replays, side quests)"),
			"the station offers them"
		)
		check(
			not FlowPlan.prologueOk({ created = 1, opening = 1 }, "hq", true)
				and FlowPlan.prologueOk({ created = 1, opening = 1 }, nil, true),
			"a replay needs a hero out of any scene (why the HQ is left first)"
		)
		check(has(HQ, "SafehouseService.leaveHq = HqService.leave"), "HqService gives the way out")
		local enter = body(MS, "function MissionService.enter(")
		check(
			string.find(
				enter,
				'local fromHq = hero.scene == "hq" and SafehouseService.leaveHq ~= nil',
				1,
				true
			) ~= nil,
			"a mission from the HQ is not 'busy'"
		)
		local leaveAt = string.find(enter, "leaveHq(player)", 1, true)
		local pocketAt = string.find(enter, "local pocket = freePocket()", 1, true)
		local checksAt = string.find(enter, "HeroicRules.canStory", 1, true)
		check(
			leaveAt ~= nil
				and pocketAt ~= nil
				and checksAt ~= nil
				and checksAt < leaveAt
				and leaveAt < pocketAt,
			"it leaves only once every rule passed, before the party and the way back are read"
		)
		check(
			string.find(enter, "SafehouseService.fighting(hero)", 1, true) ~= nil,
			"the HQ's dummies are no fight"
		)
		local replay = body(OS, "local function replay(")
		local la = string.find(replay, "leaveHq(player)", 1, true)
		local fa = string.find(replay, "FlowPlan.prologueOk", 1, true)
		check(
			la ~= nil and fa ~= nil and la < fa,
			"the prologue's replay leaves the HQ before its scene check"
		)
		check(
			string.find(replay, "SafehouseService.fighting(hero)", 1, true) ~= nil,
			"and reads the same fight rule"
		)
	end)

	---------------------------------------------------------------------------
	-- #7 a Reset inside
	---------------------------------------------------------------------------
	test(
		"Polish pass 40 #7: a Reset in your HQ or a friend's comes back inside, never in the city",
		function()
			-- the other move: the defeat's spot is the cell (far off the map), so the plain respawn rule picks a safehouse
			local x, _, z = HqRules.cell(Config, 1)
			local houses: { [number]: any } = {}
			local all = 0
			for id, s in world.safehouses do
				houses[id] = { x = s.x, z = s.z }
				all = Travel.add(all, id)
			end
			local id = Travel.respawnAt(houses, all, 1, Config.World.safehouse.homeSafehouse, x, z)
			check(
				world.safehouses[id] ~= nil,
				"a cell's map spot also picks a safehouse (" .. world.safehouses[id].name .. ")"
			)
			check(
				has(
					SH,
					"local override = SafehouseService.spawnOverride and SafehouseService.spawnOverride(hero)"
				),
				"the respawn asks the scene first"
			)
			for _, path in { HQ, VS } do
				check(
					has(path, "local previous = SafehouseService.spawnOverride"),
					path .. ": joins the respawn rule"
				)
				check(
					has(path, "return if previous then previous(hero) else nil"),
					path .. ": keeps the chain"
				)
			end
			check(
				not has(HQ, 'SafehouseService.place(hero, CFrame.new(station(v, "exit", 3)'),
				"the HQ no longer races the respawn with a second move"
			)
			check(not has(VS, "SafehouseService.place(hero, entry(pocket))\n\t\t\tend)"), "nor does a visit")
		end
	)

	---------------------------------------------------------------------------
	-- #8 the training meter
	---------------------------------------------------------------------------
	test("Polish pass 40 #8: the dummies' meter reads the true damage a second and falls to 0", function()
		local hits: { { number } } = {}
		local streak = HqRules.meterAdd(hits, nil, 0, 1000, 10)
		local r
		r, streak = HqRules.meter(hits, 0.5, 10, streak)
		check(r == 1000, "one hit: its damage over the first second")
		for t = 2, 30, 2 do
			streak = HqRules.meterAdd(hits, streak, t, 1000, 10)
		end
		r = HqRules.meter(hits, 30.5, 10, streak)
		check(r == 500, "1,000 every 2 s reads 500 (" .. r .. ")")
		local after
		after, streak = HqRules.meter(hits, 41, 10, streak)
		check(after == 0 and streak == nil, "nothing left in the window: 0, a new run next")
		streak = HqRules.meterAdd(hits, streak, 60, 3000, 10)
		check(streak == 60, "a hit into an empty meter starts a new run")
		check(
			has(HQ, "HqRules.meter(v.hits, now, H.dummy.window, v.streak)"),
			"the HQ's dummies and boss sim"
		)
		check(has(HQ, "packet.dps ~= v.sentDps"), "a falling reading is sent")
		check(
			has(HS, "HqRules.meter(m.hits, now, T.window, m.streak)"),
			"the Hall's dummies read the same meter"
		)
		check(has(HS, "if dps == 0 and m.sentDps == 0 and not ends then"), "and send their 0")
	end)

	---------------------------------------------------------------------------
	-- #9 the boss sim's slam
	---------------------------------------------------------------------------
	test(
		"Polish pass 40 #9: the boss sim's slam hits like a world boss's big hit and still never Downs",
		function()
			local S = Config.Boss.scale
			for _, L in { 1, 15, 30, 40, 50 } do
				local want = math.floor((S.dmgBase + S.dmgPerLevel * L) * H.bossSim.slamCoeff + 0.5)
				check(HqRules.bossSimSlam(Config, L) == want, "level " .. L .. ": a big hit at that level")
			end
			check(
				HqRules.bossSimSlam(Config, 99) == HqRules.bossSimSlam(Config, Config.Stats.levelCap),
				"capped"
			)
			for _, L in { 15, 30, 40 } do
				local _, hp = Sim.typical(Config, L)
				local share = HqRules.bossSimSlam(Config, L) / hp
				check(
					share >= 0.17 and share <= 0.26,
					"level " .. L .. ": about a fifth of a typical hero (" .. share .. ")"
				)
			end
			check(
				has(HQ, "math.min(HqRules.bossSimSlam(Config, v.hero.level), v.hero.health - 1)"),
				"stops at 1 health (it never Downs)"
			)
			check(
				has(HQ, "HeroService.damage(v.hero, hit, { boss = true, quiet = true, practice = true })"),
				"taken as a boss's hit"
			)
			-- a practice hit fills no Awakening meter (standing in the slam was an AFK fill; pass 41's find)
			local dmg = body(SV .. "HeroService.luau", "function HeroService.damage(")
			local guard = string.find(dmg, "if not (source and source.practice) then", 1, true)
			local hurt = string.find(dmg, "Awakening.hurt(Config, hero.meter", 1, true)
			check(guard ~= nil and hurt ~= nil and guard < hurt, "practice hits skip the meter's hurt fill")
			local fills = 0
			for _ in string.gmatch(dmg, "Awakening%.hurt%(") do
				fills += 1
			end
			check(fills == 1, "the hurt fill is the only one in damage (" .. fills .. ")")
			check(
				has(
					SV .. "BlockService.luau",
					"if not source or source.guarded or source.pvp or source.quiet then"
				),
				"quiet: no block resolve, so no perfect-block badge farm every 6 s"
			)
			check(
				has(SV .. "HeroService.luau", "and (source.enemy or source.pvp or source.boss)"),
				"boss: a flip and Shrink's evade dodge it as they dodge a boss"
			)
			check(not has(HQ, "v.hero.maxHealth * 0.1"), "the flat 10% is gone")
		end
	)

	---------------------------------------------------------------------------
	-- #10 the Trophy Wall
	---------------------------------------------------------------------------
	test("Polish pass 40 #10: a Trophy Wall nobody has picked for shows what the account earned", function()
		local profile = ProfileSchema.default()
		check(#HqRules.shownTrophies(Config, profile, 1, {}) == 0, "nothing earned: a bare wall")
		profile.stats.bossesJoined = 1
		profile.characters[1].level = 40
		profile.stats.rescues = 100
		profile.stats.contracts = 50
		local shown = HqRules.shownTrophies(Config, profile, 1, {})
		check(#shown == 3, "3 slots filled from the earned list (" .. #shown .. ")")
		check(shown[1] == 1 and shown[2] == 5 and shown[3] == 6, "in the wall's order")
		check(#HqRules.shownTrophies(Config, profile, 4, {}) == 5, "level 4's 12 slots: every one earned")
		local picked = HqRules.shownTrophies(Config, profile, 1, { 10 })
		check(#picked == 1 and picked[1] == 10, "a pick is kept as picked")
		check(#HqRules.shownTrophies(Config, profile, 1, { 2 }) == 3, "a pick not earned counts for nothing")
		check(
			has(HQ, "trophies = HqRules.shownTrophies(Config, profile, level, c.hq.trophies)"),
			"the HQ (and a visit's copy) draws it"
		)
		-- every trophy can be earned (styles: 50 of the looks there are)
		local styles = 0
		for _, list in Config.Gear.styles do
			styles += #list
		end
		check(styles >= 50, "50 styles exist to own (" .. styles .. ")")
	end)
end
