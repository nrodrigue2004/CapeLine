-- The thirty-sixth polish pass (2026-11-26; nate: "missions glitchy"): the story missions moment to moment, inside them,
-- played as a hero would on a phone (pass 29 did the gates between them). No new feature, no save change (ProfileSchema
-- untouched). #0 is a small pure sim of every story mission's steps (missions 2 to 18) for a solo hero, a squad of 3 and
-- a mixed pair (one Vigil, one Syndicate), on the real data (Config.Story steps, PocketLayout points, StoryPlan's
-- stages, branches and beat lengths, Formulas' health) at pass 8's pace (a run of Config.Move.run, a third more for
-- walls, a level's Zap Bolt x1.5 for its damage, choice cards read 4 s): each step's time, the mission's total, its
-- dead time (a walk with nothing to fight, a letterbox past the member's own last line, a side waiting on the other),
-- the walk back to the fight after a solo wipe and the hold waves that come down out of every robot's sight. The rest
-- are focused checks on each fix: pure rules in Lune, the real MissionService through the missions walker where it can
-- run, the source where only Studio can. The list is notes/Polish Pass.md ("Thirty-sixth pass"); the Studio checks are
-- notes/Tasks.md 3250-3299. Called from tests/run.luau:
--   require("./polish_pass36_test")({ test = test, check = check, Config = Config, place = ..., walker = ... })
-- ONLY="Polish pass 36" runs just these; MISSION_REPORT=1 prints the per-mission table before and after.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local W0 = T.walker
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local Formulas = require("../src/shared/Formulas")
	local GuidePlan = require("../src/shared/GuidePlan")
	local MissionRules = require("../src/shared/MissionRules")
	local PocketLayout = require("../src/shared/PocketLayout")
	local SidekickRules = require("../src/shared/SidekickRules")
	local StoryPlan = require("../src/shared/StoryPlan")
	local BossMath = require("../src/shared/BossMath")
	local S = Config.Story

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
	local MS = SV .. "MissionService.luau"

	---------------------------------------------------------------------------
	-- #0 the sim: every story mission's steps at a hero's pace
	---------------------------------------------------------------------------
	-- the pace (a model, not a tuning number; pass 8's)
	local PACE = {
		speed = Config.Move.run.speed,
		detour = 1.3,
		carry = 0.8,
		hits = 2.5, -- hits a second on a break target, a hero
		skills = 1.5,
		read = 4,
		sight = 80, -- a robot that comes down farther than this from every member stands idle (aggro 70 to 90)
		downed = Config.Pvp.downed.time + Config.Pvp.respawn.pve, -- a solo hero's Downed count, then the respawn
		fade = 0.6, -- the trip in
		result = 6, -- the result card before the trip home
	}
	local NCH = S.saveRoom.choices

	local function heroDps(level: number): number
		local basic = Config.Abilities.list.ZapBolt
		return Formulas.power(Config, level, 0)
			* basic.coeff
			* Config.Combat.powerDamage.basic
			/ 0.5
			* PACE.skills
	end
	local function hp(kind: string, level: number): number
		return if Config.Enemies[kind] then Formulas.enemyHealth(Config, kind, level) else 500
	end
	local function flat(a: { number }, b: { number }): number
		return math.sqrt((a[1] - b[1]) ^ 2 + (a[3] - b[3]) ^ 2)
	end
	-- seconds to walk from a to b (flat with the detour, plus any climb)
	local function walkT(a: { number }, b: { number }): number
		return (flat(a, b) * PACE.detour + math.max(0, b[2] - a[2]) * PACE.detour) / PACE.speed
	end
	-- a talk's lines after the Talk press (MissionService linesSeconds)
	local function linesSeconds(lines: { any }?, side: string): number
		local t = 0
		local picks: { [number]: number } = {}
		for _, l in lines or {} do
			local text = GuidePlan.lineText(l, side)
			if text and (l.side == nil or l.side == side) then
				local d = GuidePlan.duration(Config, text) + 0.4
				if type(l.when) == "table" then
					local c = l.when[1]
					picks[c] = math.max(picks[c] or 0, d)
				else
					t += d
				end
			end
		end
		for _, d in picks do
			t += d
		end
		return t
	end
	-- the order a hero takes spots that count in any order: nearest first from `from`
	local function nearestOrder(from: { number }, list: { { number } }): { { number } }
		local left = table.clone(list)
		local out = {}
		local at = from
		while #left > 0 do
			local bi, bd = 1, math.huge
			for i, p in left do
				local d = flat(at, p)
				if d < bd then
					bi, bd = i, d
				end
			end
			local p = table.remove(left, bi)
			table.insert(out, p)
			at = p
		end
		return out
	end

	-- one side's step: { t, dead, fight point?, far waves, waves, end position }
	-- ctx: { level, n (members of the side), party (all members), pos, layout, side, picks, old }
	local function stepTime(st: any, ctx: any): any
		local l = ctx.layout
		local k = st.kind
		local dps = heroDps(ctx.level) * ctx.n
		local party = SidekickRules.partyHp(Config.Sidekick, ctx.party)
		local pos = ctx.pos
		local r = { t = 0, dead = 0, far = 0, waves = 0, pos = pos, kind = k }
		local function go(to: { number }?, dead: boolean)
			if to then
				local w = walkT(pos, to)
				r.t += w
				if dead then
					r.dead += w
				end
				pos = to
			end
		end
		if k == "scene" then
			local own = select(2, StoryPlan.sceneTimed(Config, st, ctx.side, ctx.picks))
			local beat = if ctx.old
				then StoryPlan.sceneSeconds(Config, st)
				else StoryPlan.sceneSeconds(Config, st, ctx.present)
			r.t, r.dead = beat, math.max(0, beat - own)
		elseif k == "choice" then
			r.t = PACE.read
		elseif k == "talk" then
			go(l.points[st.at or "spawn"], true)
			r.t += linesSeconds(st.lines, ctx.side)
		elseif k == "reach" then
			go(l.points[st.at], (st.turrets or 0) == 0)
			if (st.turrets or 0) > 0 then
				r.fight = l.points[st.at]
			end
		elseif k == "find" then
			local list = if st.at then { l.points[st.at] } else l.lists[st.list or "clues"]
			local spots = {}
			for i = 1, st.points or 1 do
				if list and list[i] then
					table.insert(spots, list[i])
				end
			end
			-- the marker's order: the list's (before), from the nearer end each time (after, MissionRules.findNext)
			while #spots > 0 do
				local p = if ctx.old then spots[1] else MissionRules.findNext(spots, pos) :: { number }
				table.remove(spots, table.find(spots, p))
				go(p, not st.waves)
				r.t += st.seconds or 0
			end
		elseif k == "carry" then
			local list = l.lists[st.list or "people"] or {}
			local to = l.points[st.to or "spawn"]
			local people = {}
			for i = 1, st.points or 1 do
				if list[i] then
					table.insert(people, list[i])
				end
			end
			-- members share the people: n at a time
			local left = people
			while #left > 0 do
				local round = nearestOrder(pos, left)
				local take = math.min(ctx.n, #round)
				local worst = 0
				for i = 1, take do
					worst = math.max(worst, walkT(pos, round[i]) + walkT(round[i], to) / PACE.carry)
				end
				r.t += worst
				if not st.waves then
					r.dead += walkT(pos, round[1])
				end
				left = { table.unpack(round, take + 1) }
				pos = to
			end
		elseif k == "hold" then
			local list = if st.at then { l.points[st.at] } else l.lists[st.list or "stations"]
			local rings = {}
			for i = 1, st.points or 1 do
				if list and list[i] then
					table.insert(rings, list[i])
				end
			end
			local held = table.create(#rings, 0)
			local timeline = {} -- { t0, t1, where } the party stands
			local t = 0
			local done = 0
			local idx = {}
			for i, p in rings do
				idx[p] = i
			end
			while done < #rings do
				local left = {}
				for i, p in rings do
					if held[i] < st.seconds then
						table.insert(left, p)
					end
				end
				local order = nearestOrder(pos, left)
				local take = math.min(ctx.n, #order)
				local w = 0
				for i = 1, take do
					w = math.max(w, walkT(pos, order[i]))
				end
				table.insert(timeline, { t, t + w, pos, order[1] })
				t += w
				table.insert(timeline, { t, t + st.seconds, order[1], order[1] })
				t += st.seconds
				for i = 1, take do
					held[idx[order[i]]] = st.seconds
					done += 1
				end
				pos = order[take]
			end
			r.t = t
			r.fight = rings[1]
			-- the waves: one every waveGap from 2 s in, at the list's turn (before) or the nearest ring still to hold
			-- (MissionRules.holdWave); how far each lands from where the party is then
			local gap = st.waveGap or 14
			local wave = 0
			local tw = 2
			local heldAt = table.create(#rings, 0)
			while st.waves and tw < t do
				wave += 1
				-- where the party stands (or walks from) then, and the ring it is holding (or walking to)
				local here, goal = timeline[#timeline][3], timeline[#timeline][4]
				for _, seg in timeline do
					if tw >= seg[1] and tw < seg[2] then
						here, goal = seg[3], seg[4]
					end
				end
				-- rings held by then
				for i = 1, #heldAt do
					heldAt[i] = 0
				end
				for _, seg in timeline do
					if seg[3] == seg[4] and seg[2] <= tw then
						heldAt[idx[seg[3]]] = st.seconds
					end
				end
				local at = if ctx.old
					then (wave - 1) % #rings + 1
					else MissionRules.holdWave(rings, heldAt, st.seconds, here, wave)
				r.waves += 1
				if flat(goal, rings[at]) > PACE.sight then
					r.far += 1
				end
				tw += gap
			end
		elseif k == "break" then
			if st.train then
				go(l.points.trainStart, true)
				r.t += st.hits / (PACE.hits * ctx.n)
			else
				local list = if st.at then { l.points[st.at] } else l.lists[st.list or "crates"]
				local targets = {}
				for i = 1, st.points or 1 do
					if list and list[i] then
						table.insert(targets, list[i])
					end
				end
				for _, p in nearestOrder(pos, targets) do
					go(p, not st.guards)
					r.t += st.hits / (PACE.hits * ctx.n) / math.max(1, math.min(ctx.n, #targets))
					if st.guards then
						r.t += st.guards[2] * hp(st.guards[1], ctx.level) * party / dps
					end
				end
				r.fight = targets[1]
			end
		elseif k == "defeat" then
			local at = if st.room
				then l.lists.rooms[st.room]
				elseif st.at then l.points[st.at]
				else l.points.spawn
			go(at, true)
			local sum = 0
			for _, row in st.squads do
				sum += row[2] * hp(row[1], ctx.level) * party * (st.hpMult or 1)
			end
			r.t += sum / dps
			r.fight = at
		elseif k == "boss" or k == "fake" then
			local at = l.points[st.at or "boss"] or l.points.boss
			go(at, true)
			local share = if k == "fake" then Config.Enemies.fakes.crack else 1
			local sum = hp(st.enemy, ctx.level) * (st.hpMult or 1) * party * share
			if st.adds then
				sum += st.adds[2] * hp(st.adds[1], ctx.level) * party
			end
			r.t += sum / dps
			r.fight = at
		elseif k == "chase" then
			local path = l.lists.path
			go(path and path[1], true)
			r.t += hp(st.enemy, ctx.level) * (st.hpMult or 0.3) * party / dps
			r.fight = path and path[1]
		elseif k == "twin" then
			local at = l.points[st.at or "boss"]
			go(at, true)
			r.t += hp("EvilTwin", ctx.level) / heroDps(ctx.level)
			r.fight = at
		elseif k == "warframe" then
			local at = l.points.boss
			go(at, true)
			r.t += BossMath.warframeHp(Config, ctx.level) * party / dps + 3
			r.fight = at
		end
		r.pos = pos
		return r
	end

	-- one mission: sides { "hero" } (n of that side) or { "hero", "villain" } (one of each); option every card takes
	local function mission(num: number, sides: { string }, n: number, option: number, old: boolean): any
		local m = S.missions[num]
		local l = PocketLayout.build(Config, 1, m.layout)
		local picks = table.create(NCH, option)
		local level = m.minLevel
		local party = if #sides > 1 then #sides else n
		local pos: { [string]: { number } } = {}
		local present = {}
		for _, side in sides do
			pos[side] = l.points.spawn
			for _ = 1, (if #sides > 1 then 1 else n) do
				table.insert(present, { side, picks })
			end
		end
		local out = {
			num = num,
			id = m.id,
			t = PACE.fade,
			dead = PACE.fade,
			longest = 0,
			steps = {},
			wait = 0,
			far = 0,
			waves = 0,
			tail = 0,
			back = 0, -- the longest walk back to a fight after a solo wipe
			short = {},
		}
		local check: { [string]: { number } } = {}
		for i = 1, StoryPlan.stages(Config, num) do
			local shared = StoryPlan.shared(Config, num, i)
			local times = {}
			for _, side in sides do
				-- the checkpoint the stage begins with (MissionService checkpoint: where the side stands now)
				check[side] = pos[side]
				local st = if shared then m.hero[i] else StoryPlan.stage(Config, num, i, side, picks)
				if st and not (shared and side ~= sides[1]) then
					local mine = {}
					for _, p in present do
						if shared or p[1] == side then
							table.insert(mine, p)
						end
					end
					local r = stepTime(st, {
						level = level,
						n = if shared then party else (if #sides > 1 then 1 else n),
						party = party,
						pos = pos[side],
						layout = l,
						side = side,
						picks = picks,
						present = mine,
						old = old,
					})
					times[side] = r.t
					pos[side] = r.pos
					if shared then
						for _, s2 in sides do
							pos[s2] = r.pos
							times[s2] = r.t
						end
					end
					table.insert(out.steps, { stage = i, side = side, kind = r.kind, t = r.t, dead = r.dead })
					out.dead += r.dead
					out.longest = math.max(out.longest, r.dead)
					out.far += r.far
					out.waves += r.waves
					if st.kind == "scene" then
						out.tail += r.dead
					end
					if r.t < 2 and st.kind ~= "choice" then
						table.insert(out.short, string.format("%d %s %.1fs", i, st.kind, r.t))
					end
					if r.fight and #sides == 1 and n == 1 then
						local from = if old then l.points.spawn else check[side]
						out.back = math.max(out.back, walkT(from, r.fight))
					end
				else
					times[side] = times[side] or 0
				end
			end
			local slow = 0
			for _, side in sides do
				slow = math.max(slow, times[side] or 0)
			end
			for _, side in sides do
				local w = slow - (times[side] or 0)
				out.wait += w
				out.dead += w
				out.longest = math.max(out.longest, w)
			end
			out.t += slow
		end
		out.t += PACE.result
		return out
	end

	local function sweep(old: boolean): any
		local rows = {}
		for num = 2, #S.missions do
			local m = S.missions[num]
			if m.hero and m.layout then
				local row = { num = num, id = m.id }
				row.solo = mission(num, { "hero" }, 1, 1, old)
				row.soloV = mission(num, { "villain" }, 1, 2, old)
				row.squad = mission(num, { "hero" }, 3, 1, old)
				row.mixed = mission(num, { "hero", "villain" }, 1, 1, old)
				table.insert(rows, row)
			end
		end
		return rows
	end
	-- measured once, when a test or the report first asks (the suite's other runs skip it)
	local BEFORE: any, AFTER: any = nil, nil
	local function measure()
		if not AFTER then
			BEFORE, AFTER = sweep(true), sweep(false)
		end
	end

	local function report(): string
		measure()
		local lines = {
			"== Story missions at a phone hero's pace (before > after): total, dead time, longest dead stretch, scene tails, wipe walk back, far hold waves ==",
		}
		for i, a in AFTER do
			local b = BEFORE[i]
			table.insert(
				lines,
				string.format(
					"%2d %-16s solo %3.0f>%3.0f s dead %2.0f>%2.0f (longest %2.0f>%2.0f) tails %.1f>%.1f back %2.0f>%2.0f s | villain %3.0f>%3.0f dead %2.0f>%2.0f | squad3 %3.0f>%3.0f | mixed %3.0f>%3.0f wait %2.0f>%2.0f | waves far %d>%d of %d%s",
					a.num,
					a.id,
					b.solo.t,
					a.solo.t,
					b.solo.dead,
					a.solo.dead,
					b.solo.longest,
					a.solo.longest,
					b.solo.tail,
					a.solo.tail,
					b.solo.back,
					a.solo.back,
					b.soloV.t,
					a.soloV.t,
					b.soloV.dead,
					a.soloV.dead,
					b.squad.t,
					a.squad.t,
					b.mixed.t,
					a.mixed.t,
					b.mixed.wait,
					a.mixed.wait,
					b.solo.far + b.soloV.far,
					a.solo.far + a.soloV.far,
					a.solo.waves + a.soloV.waves,
					if #a.solo.short > 0 then " short: " .. table.concat(a.solo.short, ", ") else ""
				)
			)
			if process.env.MISSION_REPORT == "2" then
				local s = {}
				for _, st in a.solo.steps do
					table.insert(s, string.format("%d %s %.0f/%.0f", st.stage, st.kind, st.t, st.dead))
				end
				table.insert(lines, "      hero: " .. table.concat(s, ", "))
				s = {}
				for _, st in a.soloV.steps do
					table.insert(s, string.format("%d %s %.0f/%.0f", st.stage, st.kind, st.t, st.dead))
				end
				table.insert(lines, "      villain: " .. table.concat(s, ", "))
				s = {}
				for _, st in a.mixed.steps do
					table.insert(
						s,
						string.format("%d %s %s %.0f", st.stage, st.side:sub(1, 1), st.kind, st.t)
					)
				end
				table.insert(lines, "      mixed: " .. table.concat(s, ", "))
			end
		end
		return table.concat(lines, "\n")
	end
	if process.env.MISSION_REPORT then
		print(report())
	end

	test("Polish pass 36 #0: every story mission's steps at a phone hero's pace", function()
		measure()
		check(#AFTER == 17, "missions 2 to 18 measured (" .. #AFTER .. ")")
		local tails0, tails1, back0, back1, far0, far1 = 0, 0, 0, 0, 0, 0
		for i, a in AFTER do
			local b = BEFORE[i]
			check(
				a.solo.t > 30 and a.solo.t < 600,
				a.id .. ": a solo run takes a sane time (" .. a.solo.t .. " s)"
			)
			check(a.solo.t <= b.solo.t + 0.01, a.id .. ": never longer than before")
			check(a.solo.dead <= b.solo.dead + 0.01, a.id .. ": never more dead time than before")
			check(
				a.solo.t * 3 < S.missions[a.num].minutes * 60 * 2 + 300,
				a.id .. ": three times the model's length is inside the abandon timer"
			)
			tails0 += b.solo.tail + b.soloV.tail
			tails1 += a.solo.tail + a.soloV.tail
			back0 += b.solo.back
			back1 += a.solo.back
			far0 += b.solo.far + b.soloV.far
			far1 += a.solo.far + a.soloV.far
		end
		check(
			tails1 < tails0 * 0.5,
			string.format("solo letterbox tails halved at least (%.1f > %.1f s)", tails0, tails1)
		)
		check(
			back1 < back0 * 0.6,
			string.format("the walk back after a solo wipe (%.0f > %.0f s summed)", back0, back1)
		)
		check(far1 < far0, string.format("fewer hold waves out of sight (%d > %d)", far0, far1))
	end)

	---------------------------------------------------------------------------
	-- the fixes
	---------------------------------------------------------------------------
	-- a run of `num` for heroes of `sides` (the first leads), the story open up to it
	local function enterRun(num: number, sides: { string }, level: number): (any, { any })
		local W = W0.boot()
		local players = {}
		for i, side in sides do
			local p, story = W0.newPlayer(W, side, level)
			if i > 1 then
				p.Name, p.UserId = "Mate" .. i, i
				W.heroes[p].id = i
			end
			story.opening = true
			for k = 1, num - 1 do
				W.StoryPlan.clear(story, k)
			end
			table.insert(players, p)
		end
		W.Mission.partyOf = function()
			return { table.unpack(players, 2) }
		end
		local ok, why = W.Mission.enter(players[1], num)
		check(ok, "entered mission " .. num .. " (" .. tostring(why) .. ")")
		for _ = 1, 50 do
			W.run(0.1) -- past the trip in
		end
		return W, players
	end
	local function stageOf(num: number, side: string, pred: (any) -> boolean): number
		for i, st in S.missions[num][side] do
			if pred(st) then
				return i
			end
		end
		return 0
	end

	test(
		"Polish pass 36 #1: a camera beat lasts for the members watching it, not every side and pick",
		function()
			local st = S.missions[2].hero[5] -- the Safehouse's offer
			local all = StoryPlan.sceneSeconds(Config, st)
			local hero = StoryPlan.sceneSeconds(Config, st, { { "hero", table.create(NCH, 1) } })
			local own = select(2, StoryPlan.sceneTimed(Config, st, "hero", table.create(NCH, 1)))
			check(math.abs(hero - own) < 1e-6, "a solo Vigil's beat is their own lines' length")
			check(hero < all - 1, string.format("shorter than every side's (%.1f < %.1f)", hero, all))
			check(
				StoryPlan.sceneSeconds(Config, st, {}) == all
					and StoryPlan.sceneSeconds(Config, st, nil) == all,
				"nobody named: as before"
			)
			local both = StoryPlan.sceneSeconds(
				Config,
				st,
				{ { "hero", table.create(NCH, 1) }, { "villain", table.create(NCH, 2) } }
			)
			check(both >= hero and both <= all, "a mixed pair waits for the longer of their two")
			-- no beat is ever shorter than its camera's own seconds
			for _, m in S.missions do
				for _, s in m.hero or {} do
					if s.kind == "scene" then
						check(
							StoryPlan.sceneSeconds(Config, s, { { "hero", table.create(NCH, 0) } })
								>= (s.seconds or 0),
							m.id .. ": a beat keeps its camera's seconds"
						)
					end
				end
			end
			check(
				has(MS, "track.need = StoryPlan.sceneSeconds(Config, st, present)"),
				"MissionService times the party's"
			)
		end
	)

	test(
		"Polish pass 36 #2: a hold wave comes down at the ring the party is holding, not the list's turn",
		function()
			local rings = { { 0, 0, 0 }, { 260, 0, 0 }, { 450, 0, 0 } }
			check(
				MissionRules.holdWave(rings, { 0, 0, 0 }, 6, { 440, 0, 0 }, 1) == 3,
				"the party at ring 3: wave 1 there"
			)
			check(
				MissionRules.holdWave(rings, { 6, 0, 0 }, 6, { 10, 0, 0 }, 2) == 2,
				"ring 1 held: the next one left"
			)
			check(
				MissionRules.holdWave(rings, { 6, 6, 6 }, 6, { 10, 0, 0 }, 2) == 2,
				"all held: the list's turn"
			)
			check(MissionRules.holdWave(rings, { 0, 0, 0 }, 6, nil, 3) == 3, "nobody placed: the list's turn")
			check(has(MS, "MissionRules.holdWave("), "holdStep uses it")
		end
	)

	test("Polish pass 36 #3: an unanswered choice offers SKIP AHEAD after 45 s, not 150", function()
		local F = S.failsafe
		check(F.stallBy and F.stallBy.choice == 45, "Config.Story.failsafe.stallBy.choice 45")
		check(
			MissionRules.stalled(F, "choice", 45) and not MissionRules.stalled(F, "choice", 44),
			"45 s for a card"
		)
		check(
			not MissionRules.stalled(F, "boss", 100) and MissionRules.stalled(F, "boss", 150),
			"others keep 150"
		)
		check(not MissionRules.stalled(F, "scene", 999), "a camera beat never")
	end)

	test(
		"Polish pass 36 #4: a solo or wiped hero comes back at the stage's checkpoint, not the pocket spawn",
		function()
			check(MissionRules.respawnAt({ 1, 2, 3 }, { 9, 9, 9 })[1] == 1, "the checkpoint first")
			check(MissionRules.respawnAt(nil, { 9, 9, 9 })[1] == 9, "else the spawn")
			check(MissionRules.checkOk(true, false, 13, 10, 30, false), "standing on a floor sets it")
			check(not MissionRules.checkOk(false, false, 13, 10, 30, false), "not while Downed or defeated")
			check(not MissionRules.checkOk(true, true, 13, 10, 30, false), "not mid-trip")
			check(not MissionRules.checkOk(true, false, 80, 10, 30, false), "not high in the air")
			check(not MissionRules.checkOk(true, false, 13, 10, 30, true), "not fallen out")
			check(not MissionRules.checkOk(true, false, 13, nil, 30, false), "not over nothing")
			check(
				has(MS, "checkpoint(run)") and has(MS, "MissionRules.respawnAt(checks and checks[side]"),
				"wired"
			)
			check(has(MS, "(run :: any).checks = nil"), "a task force's next leg forgets the old pocket's")
			if not T.place or not W0 then
				return
			end
			-- on the real service: The Signal (Crane Tower), up top, then defeated at the Warden with nobody standing
			local W, players = enterRun(5, { "hero" }, 8)
			local p = players[1]
			local run = W.Mission.runOf(p)
			local top = run.layout.points.top
			local hero = W.heroes[p]
			hero.pos = (require("@lune/roblox") :: any).Vector3.new(top[1], top[2] + 3, top[3])
			W.Mission.jumpStage(
				p,
				stageOf(5, "hero", function(st)
					return st.kind == "boss"
				end)
			)
			hero.alive = false
			local cf = W.stubs.SafehouseService.spawnOverride(hero)
			local sp = run.layout.points.spawn
			check(cf ~= nil, "a spot")
			check(
				cf and math.abs(cf.Position.Y - sp[2]) > 100,
				"back up on the tower with the Warden (the spawn is at its foot)"
			)
			check(#W.errors == 0, "no script errors: " .. (W.errors[1] or ""))
		end
	)

	test(
		"Polish pass 36 #5: a camera beat's held fake follows the party's size when a member leaves",
		function()
			check(
				has(MS, "for _, a in run.actors do\n\t\tfor _, id in a.ids do"),
				"rescale reads the held actors"
			)
			if not T.place or not W0 then
				return
			end
			-- Framed: the bridge beat holds Radiant for the fake step; a mate leaves during it
			local W, players = enterRun(3, { "hero", "hero" }, 4)
			local a, b = players[1], players[2]
			local run = W.Mission.runOf(a)
			W.Mission.jumpStage(
				a,
				stageOf(3, "hero", function(st)
					return st.kind == "scene" and st.focus == "boss"
				end)
			)
			W.run(0.1)
			local held = nil
			for _, act in run.actors do
				held = held or act.ids[1]
			end
			check(held ~= nil, "the beat holds Radiant")
			local before = held and W.enemies[held].maxHealth or 0
			W.Mission.leave(b)
			for _ = 1, 10 do
				W.run(0.1)
			end
			local k = Config.Sidekick.partyHp[1] / Config.Sidekick.partyHp[2]
			check(
				held and math.abs(W.enemies[held].maxHealth - before * k) < 0.01,
				"Radiant's health went to one hero's (it stayed at two's)"
			)
			check(#W.errors == 0, "no script errors: " .. (W.errors[1] or ""))
		end
	)

	test("Polish pass 36 #6: an evil twin is never scaled with the party", function()
		check(has(MS, "for _, id in t.twinOf do\n\t\t\tseen[id] = true"), "a step's twins")
		check(has(MS, "for _, id in a.twins do\n\t\t\tseen[id] = true"), "a beat's held twins")
	end)

	test("Polish pass 36 #7: a member who leaves takes the copy a camera beat holds for them", function()
		check(has(MS, "local id = a.twins[player]"), "releaseMember drops the leaver's held twin")
		if not T.place or not W0 then
			return
		end
		local W, players = enterRun(4, { "hero", "hero" }, 5)
		local a, b = players[1], players[2]
		local run = W.Mission.runOf(a)
		W.Mission.jumpStage(
			a,
			stageOf(4, "hero", function(st)
				return st.kind == "scene" and st.focus == "copy"
			end)
		)
		W.run(0.1)
		local twinOfB, twinOfA = nil, nil
		for _, act in run.actors do
			twinOfB = twinOfB or act.twins[b]
			twinOfA = twinOfA or act.twins[a]
		end
		check(twinOfB ~= nil and twinOfA ~= nil, "the beat holds both twins")
		W.Mission.leave(b)
		for _ = 1, 10 do
			W.run(0.1)
		end
		check(twinOfB and not W.enemies[twinOfB].alive, "the leaver's held twin is gone")
		check(twinOfA and W.enemies[twinOfA].alive, "the stayer's stays")
		check(#W.errors == 0, "no script errors: " .. (W.errors[1] or ""))
	end)

	test("Polish pass 36 #8: a squadmate left out of a story mission is told why", function()
		check(MissionRules.leftOut({ alive = true }, false, true, false) == "combat", "mid-fight: combat")
		check(
			MissionRules.leftOut({ alive = false, downed = true }, false, true, false) == "busy",
			"Downed: busy"
		)
		check(MissionRules.leftOut({ alive = true }, false, false, true) == "busy", "mid-trip: busy")
		local SQ = SV .. "SquadService.luau"
		check(
			not has(SQ, "<= Q.missionRange and not HeroService.inCombat(mh)"),
			"partyOf no longer drops a mate in a fight silently"
		)
		check(has(MS, "reason = MissionRules.leftOut("), "MissionService.enter tells them")
	end)

	test("Polish pass 36 #9: a cracked fake held for its film can't be finished off", function()
		check(has(MS, "e.dmgMult = 0\n\t\t-- (polish pass 36)"), "kept fake")
		check(
			has(MS, "\t\te.untouchable = true\n\t\t-- (missions QA 2026-11-23, nate's Radiant soft-lock"),
			"untouchable while kept"
		)
	end)

	test("Polish pass 36 #10: a find or carry wave aims at its own side's goal", function()
		check(has(MS, "local at = stepTarget(run, track, by or run.player)"), "the side's own member")
	end)

	test(
		"Polish pass 36 #11: a find step's marker walks the spots left from the nearer end of the list",
		function()
			local list = { { 0, 0, 80 }, { 0, 0, -20 }, { 0, 0, -110 } } -- Hero Hall's cores, gate by gate
			check(
				MissionRules.findNext(list, { 0, 0, -105 })[3] == -110,
				"from the last gate: its own core first"
			)
			check(MissionRules.findNext(list, { 0, 0, 170 })[3] == 80, "from the spawn: the list's first")
			check(MissionRules.findNext({ list[2] }, { 0, 0, 999 })[3] == -20, "one left: that one")
			check(MissionRules.findNext({}, nil) == nil, "none: nil")
			check(
				has(MS, "return MissionRules.findNext(left, from and { from.X, from.Y, from.Z })"),
				"stepTarget uses it"
			)
			measure()
			local hall = 0
			for i, a in AFTER do
				if a.id == "HeroHall" then
					hall = BEFORE[i].solo.longest - a.solo.longest
				end
			end
			check(hall > 10, string.format("Hero Hall's longest quiet walk %.0f s shorter", hall))
		end
	)

	test("Polish pass 36 #12: a reach step one member finishes brings the rest of their side up", function()
		local R = S.regroup
		check(R and R.far == 60 and R.below == 20, "Config.Story.regroup { far 60, below 20 }")
		check(MissionRules.leftBehind(R, { 0, 3, 0 }, { 0, 183, 0 }), "at the tower's foot: left behind")
		check(MissionRules.leftBehind(R, { 90, 3, 0 }, { 0, 3, 0 }), "90 studs off: left behind")
		check(not MissionRules.leftBehind(R, { 20, 180, 0 }, { 0, 183, 0 }), "beside it: stays")
		if not T.place or not W0 then
			return
		end
		local W, players = enterRun(5, { "hero", "hero" }, 8)
		local a, b = players[1], players[2]
		local run = W.Mission.runOf(a)
		W.Mission.jumpStage(
			a,
			stageOf(5, "hero", function(st)
				return st.kind == "reach"
			end)
		)
		W.run(0.1)
		local top = run.layout.points.top
		W.heroes[a].pos = (require("@lune/roblox") :: any).Vector3.new(top[1], top[2] + 3, top[3])
		for _ = 1, 12 do
			W.run(0.1)
		end
		local bp = W.heroes[b].pos
		check(
			math.abs(bp.Y - top[2]) < 10 and math.sqrt((bp.X - top[1]) ^ 2 + (bp.Z - top[3]) ^ 2) < 20,
			"the mate is up on the tower beside the leader"
		)
		check(#W.errors == 0, "no script errors: " .. (W.errors[1] or ""))
	end)

	return { mission = mission, sweep = sweep, PACE = PACE }
end
