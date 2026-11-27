-- The thirty-eighth polish pass (2026-11-27): the Downed, revive and respawn loop end to end (DeathService, HeroService's
-- health and grace, SafehouseService's respawns, Travel's respawn rule, the squad's help), everywhere a hero goes down:
-- the open city, incidents, events, contracts, world and story bosses, mission pockets, underwater, PvP and the Crater,
-- the HQ. No new feature, no save change (ProfileSchema untouched). #0 is a small pure sim of the time a hero is out of
-- the action per situation (Downed, the respawn wait, the walk back to the fight on the real map: safehouse pads,
-- incident streets, boss arenas, the Crater) and per level (how long a revived hero stands under the pack that downed
-- it, the revive farm's Renown a minute), before and after. The rest are focused checks on each fix: pure rules in
-- Lune, the source where only Studio can. The list is notes/Polish Pass.md ("Thirty-eighth pass"); the Studio checks
-- are notes/Tasks.md 3350-3399. Called from tests/run.luau:
--   require("./polish_pass38_test")({ test = test, check = check, Config = Config, world = world })
-- ONLY="Polish pass 38" runs just these; DEATH_REPORT=1 prints the tables.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local PvpRules = require("../src/shared/PvpRules")
	local Travel = require("../src/shared/Travel")
	local Formulas = require("../src/shared/Formulas")
	local Progress = require("../src/shared/Progress")
	local IncidentSpots = require("../src/shared/IncidentSpots")
	local WorldMap = require("../src/shared/WorldMap")
	local Rng = require("../src/shared/Rng")
	local D = Config.Pvp.downed
	local REPORT = process.env.DEATH_REPORT == "1"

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
	local SV = "src/server/Services/"
	local DS = SV .. "DeathService.luau"
	local SH = SV .. "SafehouseService.luau"

	---------------------------------------------------------------------------
	-- #0 the sim: seconds out of the action, per situation and level
	---------------------------------------------------------------------------
	test("Polish pass 38 #0: time out of the action after going down, per situation and level", function()
		local world = T.world or WorldMap.build(Config, 202647)
		local RUN, SWIM = Config.Move.run.speed, Config.Move.swim.base
		-- the rules before this pass (the old numbers) and now (Config, through the same pure rules the server reads)
		local OLD = {
			solo = D.time, -- nobody near: the whole count
			sceneWait = Config.Pvp.respawn.pve, -- a pocket still waited for the safehouse pick
			holds = false, -- a revive in progress was lost to the count
		}
		local function downFor(rules: string, near: boolean, reviveAt: number?): (number, boolean)
			-- seconds Downed, and whether the hero stood up (revived) or was defeated
			local done = reviveAt and reviveAt + PvpRules.reviveTime(Config, "Powerhouse")
			if rules == "old" then
				local ends = if near then D.time else OLD.solo
				if done and done <= ends then
					return done, true
				end
				return ends, false
			end
			local ends = PvpRules.downEnds(Config, 0, 0, near, done)
			if done and done <= ends then
				return done, true
			end
			return ends, false
		end
		local function respawnFor(rules: string, own: boolean, pvp: boolean): number
			if rules == "old" then
				return if pvp
					then Config.Pvp.respawn.pvp
					else (if own then OLD.sceneWait else Config.Pvp.respawn.pve)
			end
			return PvpRules.respawnWait(Config, pvp, own)
		end

		-- the walk back from the respawn (the nearest safehouse, every one visited) to where the hero went down
		local pads: { { x: number, y: number, z: number, id: number } } = {}
		local houses: { [number]: { x: number, z: number } } = {}
		for id, s in world.safehouses do
			houses[id] = { x = s.x, z = s.z }
			for _, p in s.respawn do
				table.insert(pads, { x = p.x, y = p.y, z = p.z, id = id })
			end
		end
		local all = 0
		for id in world.safehouses do
			all = Travel.add(all, id)
		end
		local function back(x: number, z: number): (number, number)
			local id = Travel.respawnAt(houses, all, 0, Config.World.safehouse.homeSafehouse, x, z)
			local best = math.huge
			for _, p in pads do
				if p.id == id then
					best = math.min(best, math.sqrt((p.x - x) ^ 2 + (p.z - z) ^ 2))
				end
			end
			return best, id
		end
		-- incident streets: 60 to 300 studs from heroes all over the map (IncidentSpots, as the spawner places them)
		local rng = Rng.new(3838)
		local walks: { number } = {}
		local camped = 0
		local aggro = 0
		for _, kind in { "SparkDrone", "Grunt", "Brute" } do
			local e = Config.Enemies[kind]
			if e and e.aggro then
				aggro = math.max(aggro, e.aggro)
			end
		end
		aggro = math.max(aggro, 90)
		for _ = 1, 240 do
			local x, z = rng:range(-1300, 1300), rng:range(-1300, 1300)
			local s = IncidentSpots.find(Config, world, "street", x, z, 60, 300, rng)
			if s then
				local d = back(s.x, s.z)
				table.insert(walks, d / RUN)
				if d <= aggro then
					camped += 1 -- the respawn pad stands inside the robots' sight of the fight that downed them
				end
			end
		end
		table.sort(walks)
		check(#walks >= 150, "incident streets sampled (" .. #walks .. ")")
		local walkMid = walks[math.ceil(#walks / 2)]
		local walkWorst = walks[#walks]
		local campShare = camped / #walks

		-- world boss arenas
		local arenas: { any } = {}
		for id, def in Config.Boss.bosses do
			local x, _, z = WorldMap.bossArena(Config, world, id)
			if not x then
				if def.arena == "plaza" then
					x, z = world.downtown.beacon.x, world.downtown.beacon.z
				elseif def.arena == "OldQuarry" then
					for _, lm in world.landmarks do
						if lm.id == "OldQuarry" then
							x, z = lm.centre.x, lm.centre.z
						end
					end
				elseif def.arena == "trench" then
					x, z = Config.Deep.trench.arena.x, Config.Deep.trench.arena.z
				end
			end
			if x and z then
				local d = back(x, z)
				local speed = if def.arena == "trench" then SWIM else RUN
				table.insert(arenas, { id, d / speed })
			end
		end
		table.sort(arenas, function(a, b)
			return a[2] < b[2]
		end)
		check(#arenas >= 6, "boss arenas found (" .. #arenas .. ")")
		local bossMid = arenas[math.ceil(#arenas / 2)][2]
		local bossWorst = arenas[#arenas]
		-- the Crater: from the nearest safehouse to its border (PvP defeat: no Downed)
		local craterWalk = 0
		for _, lm in world.landmarks do
			if lm.id == "CometCrater" then
				local d = back(lm.centre.x, lm.centre.z)
				craterWalk = math.max(0, d - 200) / RUN
			end
		end

		-- the situations: { name, near, reviveAt, own respawn, pvp, walk back }
		local rows = {
			{ "City incident, solo, waits", false, nil, false, false, walkMid },
			{ "City incident, solo, Give Up", false, "giveUp", false, false, walkMid },
			{ "City, squadmate revives (2 s away)", true, 2, false, false, 0 },
			{ "City, revive started at 8.5 s", true, 8.5, false, false, walkMid },
			{ "Incident, solo, farthest street", false, nil, false, false, walkWorst },
			{ "Mission pocket, solo (story boss)", false, nil, true, false, 0 },
			{ "Mission pocket, squad wiped", false, nil, true, false, 0 },
			{ "World boss, solo (median arena)", false, nil, false, false, bossMid },
			{ "World boss, solo (" .. bossWorst[1] .. ")", false, nil, false, false, bossWorst[2] },
			{ "PvP defeat in the Crater", false, "pvp", false, true, craterWalk },
		}
		local function total(rules: string, r: any): (number, number, number)
			local downT, up
			if r[3] == "giveUp" then
				downT, up = D.giveUp, false
				return downT, 0, r[6]
			elseif r[3] == "pvp" then
				return 0, respawnFor(rules, false, true), r[6]
			end
			downT, up = downFor(rules, r[2], r[3])
			if up then
				return downT, 0, 0
			end
			return downT, respawnFor(rules, r[4], false), r[6]
		end
		local out = {}
		local after: { [string]: number } = {}
		for _, r in rows do
			local a1, a2, a3 = total("old", r)
			local b1, b2, b3 = total("new", r)
			after[r[1]] = b1 + b2 + b3
			table.insert(
				out,
				string.format(
					"| %s | %.1f > %.1f | %.1f > %.1f | %.0f > %.0f | %.0f > %.0f |",
					r[1],
					a1,
					b1,
					a2,
					b2,
					a3,
					b3,
					a1 + a2 + a3,
					b1 + b2 + b3
				)
			)
			check(b1 + b2 + b3 <= a1 + a2 + a3 + 1e-6, r[1] .. ": never longer out than before")
		end
		check(after["Mission pocket, solo (story boss)"] <= 5, "a solo hero in a pocket is back within 5 s")
		check(
			after["City incident, solo, waits"] <= D.soloTime + Config.Pvp.respawn.pve + walkMid + 1e-6,
			"city solo"
		)
		check(after["City, revive started at 8.5 s"] < 12, "a late revive is not lost to the count")

		-- per level: a revived hero under the pack that downed it (3 Crane Troopers' bursts on it), and the revive farm
		local trooper = Config.Enemies.SparkDrone
		local lv = {}
		for _, L in { 10, 20, 30, 40 } do
			local hp = Formulas.health(Config, L, 0)
			local dps = 3
				* trooper.burst.shots
				* Formulas.enemyDamage(Config, "SparkDrone", L)
				/ trooper.burst.every
			local stands = D.reviveGrace + D.reviveHealth * hp / dps
			local cycle = PvpRules.reviveTime(Config, "Powerhouse") + stands
			local farmOld = D.reviveRenown * Progress.rookie(Config, L) * 60 / cycle
			-- now: the cap over an hour of trading Downs (both ways, each the other's helper)
			local book: PvpRules.ReviveBook = {}
			local paid, t = 0, 0
			while t < 3600 do
				paid += PvpRules.reviveRenown(Config, book, 1, 2, t)
				t += cycle
			end
			local farmNew = paid * Progress.rookie(Config, L) / 60
			local _, incident = Progress.earn(Config, "incident", L)
			table.insert(
				lv,
				string.format("| %d | %.1f | %.0f > %.1f | %d |", L, stands, farmOld, farmNew, incident)
			)
			check(farmNew <= incident, "level " .. L .. ": a revive farm pays under one incident a minute")
			check(stands >= D.reviveGrace, "level " .. L .. ": the grace stands")
		end
		if REPORT then
			print("\nTime out of the action (s, before > after): Downed | respawn wait | walk back | total")
			print("| Situation | Downed | Respawn | Back | Total |")
			for _, l in out do
				print(l)
			end
			print(
				string.format(
					"walk back: incident median %.1f s, worst %.1f s; boss median %.1f s; Crater %.1f s; respawn pad within %d studs of the fight: %.0f%% of %d",
					walkMid,
					walkWorst,
					bossMid,
					craterWalk,
					aggro,
					campShare * 100,
					#walks
				)
			)
			for _, a in arenas do
				print(string.format("  boss %s: %.1f s back", a[1], a[2]))
			end
			print(
				"\nPer level: | Level | revived, s standing under 3 troopers | revive farm Renown a minute | one incident's Renown |"
			)
			for _, l in lv do
				print(l)
			end
		end
	end)

	---------------------------------------------------------------------------
	-- #1 the solo count and #2 the revive hold (PvpRules.downEnds)
	---------------------------------------------------------------------------
	test("Polish pass 38 #1: nobody near to revive: the solo count; help near: the full one", function()
		check(D.soloTime and D.soloTime < D.time and D.helpRange, "Pvp.downed.soloTime and helpRange")
		check(
			PvpRules.downEnds(Config, 100, 100, false, nil) == 100 + D.soloTime,
			"nobody ever near: soloTime"
		)
		check(PvpRules.downEnds(Config, 100, 106, true, nil) == 100 + D.time, "help near: the full count")
		check(
			PvpRules.downEnds(Config, 100, 103, false, nil) == 103 + D.soloTime,
			"help left at 3 s: soloTime after"
		)
		check(PvpRules.downEnds(Config, 100, 108, false, nil) == 100 + D.time, "never past the full count")
		check(
			has(DS, "local function helpNear(hero: any, pos: Vector3?): boolean"),
			"DeathService looks for help"
		)
		check(has(DS, "FlagService.canSupport(other, hero)"), "only a hero who may support them (phase, PvP)")
		check(
			has(DS, "d.untilT = PvpRules.downEnds(Config, d.at, d.helpAt, near"),
			"every step reads the rule"
		)
	end)

	test("Polish pass 38 #2: a revive in progress holds the count", function()
		local done = 100 + 8.5 + 3
		check(PvpRules.downEnds(Config, 100, 108.5, true, done) > done, "a revive from 8.5 s finishes")
		check(has(DS, "d.reviver and d.reviver.doneAt"), "the step passes the revive's end")
	end)

	---------------------------------------------------------------------------
	-- #3 a scene's own respawn: back at once, no pick
	---------------------------------------------------------------------------
	test(
		"Polish pass 38 #3: a pocket's respawn comes at once, and the safehouse pick is not taken there",
		function()
			check(PvpRules.respawnWait(Config, false, true) == 0, "own spot: at once")
			check(
				PvpRules.respawnWait(Config, false, false) == Config.Pvp.respawn.pve,
				"the city: the 5 s pick"
			)
			check(PvpRules.respawnWait(Config, true, true) == Config.Pvp.respawn.pvp, "PvP keeps its wait")
			check(
				has(SH, "function SafehouseService.ownRespawn(hero: any): boolean"),
				"SafehouseService.ownRespawn"
			)
			check(
				has(DS, "PvpRules.respawnWait(Config, false, SafehouseService.ownRespawn(hero)) <= 0"),
				"the defeat"
			)
			check(
				has(DS, "if SafehouseService.ownRespawn(hero) then\n\t\treturn {}"),
				"no safehouse list there"
			)
			check(
				string.find(
					src(SH),
					"function SafehouseService.chooseRespawn.-ownRespawn%(hero%) then%s+return false"
				) ~= nil,
				"the pick is refused there"
			)
		end
	)

	---------------------------------------------------------------------------
	-- #4 the revive Renown pop's cap
	---------------------------------------------------------------------------
	test("Polish pass 38 #4: the revive Renown pop is capped per pair and per hour", function()
		local cap = D.renownCap
		local book: PvpRules.ReviveBook = {}
		local paid = 0
		for i = 1, cap.pair + 2 do
			paid += PvpRules.reviveRenown(Config, book, 1, 2, i * 10)
		end
		check(paid == cap.pair * D.reviveRenown, "pair cap")
		check(PvpRules.reviveRenown(Config, book, 1, 3, 60) == D.reviveRenown, "another hero pays")
		check(
			PvpRules.reviveRenown(Config, book, 1, 2, 10 + cap.pairWindow + 1) == D.reviveRenown,
			"the window frees"
		)
		local b2: PvpRules.ReviveBook = {}
		local n = 0
		for i = 1, cap.hour + 5 do
			if PvpRules.reviveRenown(Config, b2, 7, 100 + i, i) > 0 then
				n += 1
			end
		end
		check(n == cap.hour, "hour cap (" .. n .. ")")
		check(PvpRules.reviveRenown(Config, b2, 7, 999, 3700) > 0, "an hour on, paid again")
		check(
			has(DS, "PvpRules.reviveRenown(Config, reviveBook, helper.id, hero.id, os.clock())"),
			"DeathService pays it"
		)
		check(has(DS, "HeroService.Supported:Fire(helper"), "the boss support is still sent")
	end)

	---------------------------------------------------------------------------
	-- #5 the grace ends at the first cast; #6 a respawn's grace
	---------------------------------------------------------------------------
	test("Polish pass 38 #5: the revive grace ends at the hero's first cast or throw", function()
		check(PvpRules.graceOn(12.5, 10, 4, 11), "no cast since: on")
		check(not PvpRules.graceOn(12.5, 10, 10.5, 11), "cast since: off")
		check(not PvpRules.graceOn(12.5, 10, 4, 13), "time over: off")
		check(PvpRules.graceOn(12.5, nil, 11, 11), "no start: as before")
		check(not PvpRules.graceOn(nil, nil, nil, 1), "none")
		check(
			has(
				SV .. "HeroService.luau",
				"PvpRules.graceOn(hero.reviveSafeUntil, hero.reviveSafeFrom, hero.lastCast, now)"
			),
			"HeroService.reviveSafe reads it"
		)
		local _, n = string.gsub(src(DS), "hero.reviveSafeFrom = os.clock%(%)", "")
		check(n == 2, "revive and standUp start it (" .. n .. ")")
	end)

	test("Polish pass 38 #6: a new body has a moment robots and bosses miss", function()
		check((D.respawnGrace or 0) > 0, "Pvp.downed.respawnGrace")
		check(has(SH, "hero.reviveSafeUntil = now + (Config.Pvp.downed.respawnGrace or 0)"), "landed sets it")
		local _, n = string.gsub(src(SH), "placeCharacter%(hero, %w+%)\n%s+landed%(hero%)", "")
		check(n == 2, "after both placements (" .. n .. ")")
	end)

	---------------------------------------------------------------------------
	-- #7 Downed mid-carry; #8 leaving while Downed
	---------------------------------------------------------------------------
	test("Polish pass 38 #7: a Downed carrier keeps the citizen or commuter for a revive", function()
		check(PvpRules.holdsCarry(false, true, false), "Downed: holds")
		check(PvpRules.holdsCarry(true, false, false), "standing: holds")
		check(not PvpRules.holdsCarry(false, false, false), "defeated: lets go")
		check(not PvpRules.holdsCarry(true, false, true), "travelling: lets go")
		check(
			has(SV .. "SiteKit.luau", "PvpRules.holdsCarry(hero.alive == true, true, hero.traveling == true)"),
			"SiteKit"
		)
		check(
			has(
				SV .. "UnderwaterService.luau",
				"PvpRules.holdsCarry(hero.alive == true, hero.downed == true, hero.traveling == true)"
			),
			"UnderwaterService"
		)
	end)

	test("Polish pass 38 #8: leaving while Downed by robots is not a PvP defeat", function()
		check(PvpRules.resetOutcome(true, false, 5) == "giveUp", "Downed")
		check(PvpRules.resetOutcome(false, false, 5) == "plain", "waiting to respawn")
		check(PvpRules.resetOutcome(false, true, 5) == "pvp", "standing: still the PvP defeat")
		check(
			has(DS, 'PvpRules.resetOutcome(downs[hero.id] ~= nil, hero.alive == true, winner.id) ~= "pvp"'),
			"onLeaving reads it"
		)
	end)
end
