-- The eighth polish pass (2026-11-23; nate: "missions glitchy", "lacks so much polish"; pillars: no boring downtime,
-- every action satisfying, the first 30 minutes fun with no tutorial): every story mission one by one. The missions
-- walker (tests/missions_walk_test.luau) teleports and kills a robot a tick, so it proves a mission ends but not how
-- it plays. The paced walk below plays each mission on the same real MissionService and StoryService at a hero's
-- pace: the party runs to each spot (Config.Move.sprint, with a detour for walls), robots come at it and fall to the
-- party's damage (a level's Zap Bolt with skills, x members, against Formulas.enemyHealth with the step's and the
-- party's health), prompts are held their seconds, people carried to their pad, choice cards read for 4 s. Every
-- tick is a fight (a step robot within reach, a target being hit), a scene (camera beat, talk lines, choice card)
-- or downtime; the walk reports each mission's length and its longest downtime. The list is notes/Polish Pass.md
-- ("Eighth pass"). Called from tests/run.luau:
--   require("./polish_pass8_test")({ test = test, check = check, Config = Config, place = ..., walker = ... })
-- ONLY="Polish pass 8" runs just these; PACE_REPORT=1 prints the per-mission table.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local Wk = T.walker
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local roblox = require("@lune/roblox")
	local Formulas = require("../src/shared/Formulas")
	local StoryPlan = require("../src/shared/StoryPlan")
	local Vector3 = roblox.Vector3
	local S = Config.Story

	-- the pace (a model, not a tuning number: what a fresh hero of the mission's level does)
	local PACE = {
		dt = 0.2,
		-- the run, not the sprint: a phone player rarely holds the sprint, and a new hero looks round as it goes
		speed = Config.Move.run.speed,
		detour = 1.3, -- walls, props and stairs: a real path is about this much longer than the straight line
		carry = 0.8, -- a carried person slows the hero to this share
		shoot = 30, -- a robot this near is being hit (ranged powers)
		near = 40, -- a step robot this near is a fight going on
		melee = 14, -- a break target this near is being hit
		hits = 2.5, -- hits a second on a break target, a hero
		skills = 1.5, -- the hero's damage over its basic alone (skills, combos, supers)
		read = 4, -- seconds a choice card is read
		robot = 12, -- studs a second a robot closes in at, from `aggro`
		aggro = 90,
	}

	local function heroDps(level: number): number
		local basic = Config.Abilities.list.ZapBolt
		return Formulas.power(Config, level, 0)
			* basic.coeff
			* Config.Combat.powerDamage.basic
			/ 0.5
			* PACE.skills
	end

	local function v3(p: any, up: number?): any
		return Vector3.new(p[1], p[2] + (up or 0), p[3])
	end

	-- one mission at a hero's pace: side, party size (1 or 3, same side), the option every choice takes
	-- custom (a task force or a Showdown): { level, minutes, enter = function(W, players) -> (ok, why) }
	local function pace(num: number, side: string, party: number, option: number?, custom: any?): any
		local W = Wk.boot()
		local m = if custom then custom else S.missions[num]
		local level = m.minLevel or m.level
		local player, story = Wk.newPlayer(W, side, level)
		local out: any = { stages = {}, errors = W.errors, robots = 0, waves = 0, levels = {}, bossHp = 0 }
		-- real health on every robot (the walker's are 100), and its health multipliers
		local spawnAt, tune = W.Enemy.spawnAt, W.Enemy.tune
		W.Enemy.spawnAt = function(kind, pos, lv, ...)
			local id = spawnAt(kind, pos, lv, ...)
			local e = W.enemies[id]
			local k = if kind == "Twin" then "EvilTwin" else kind
			local hp = if Config.Enemies[k] then Formulas.enemyHealth(Config, k, lv or level) else 500
			e.health, e.maxHealth, e.kind = hp, hp, k
			out.robots += 1
			out.levels[lv or level] = true
			return id
		end
		W.Enemy.tune = function(id, opts)
			tune(id, opts)
			local e = W.enemies[id]
			if e and opts and opts.hpMult then
				e.health *= opts.hpMult
				e.maxHealth *= opts.hpMult
			end
		end
		local mates = {}
		local function ready(st: any)
			st.opening = true
			for k = 1, num - 1 do
				StoryPlan.clear(st, k)
			end
			for _, ch in S.choices do
				if ch.mission < num or (ch.mission == 1 and num > 1) then
					st.choices[ch.num] =
						math.min(option or 1, #ch[if side == "villain" then "villain" else "hero"])
				end
			end
		end
		ready(story)
		for i = 2, party do
			local mp, mstory = Wk.newPlayer(W, side, level)
			mp.Name, mp.UserId = "Mate" .. i, i
			W.heroes[mp].id = i
			ready(mstory)
			table.insert(mates, mp)
		end
		if #mates > 0 then
			W.Mission.partyOf = function()
				return mates
			end
		end
		local ok, why
		if custom then
			local players = { player }
			for _, mp in mates do
				table.insert(players, mp)
			end
			ok, why = custom.enter(W, players)
		else
			ok, why = W.Mission.enter(player, num)
		end
		if not ok then
			out.stuck = "could not enter: " .. tostring(why)
			return out
		end
		local hero = W.heroes[player]
		local dps = heroDps(level) * party
		local start = W.clock
		local limit = start + m.minutes * 60 * 3
		local stage, stageAt, leg, nStage = 0, start, nil, 0
		local quiet, quietAt, quietKind = 0, start, "start"
		out.longest, out.longestAt = 0, "none"
		local passive, passiveKind = 0, "start"
		out.passive, out.passiveAt = 0, "none"
		local askedAt: { [any]: number } = {}
		local held: { [any]: number } = {}
		local carrying: { [any]: any } = {}
		local dt = PACE.dt
		-- the party runs toward p (mates a few studs aside); true once the leader is within `r`
		-- (a chase is run flat out: the sprint, cutting corners after the runner)
		local function go(p: any, r: number, slow: number?, sprint: boolean?): boolean
			local d = p - hero.pos
			local dist = d.Magnitude
			if dist <= r then
				return true
			end
			local step = if sprint
				then Config.Move.sprint.speed * dt
				else PACE.speed * (slow or 1) * dt / PACE.detour
			hero.pos = if dist <= step then p else hero.pos + d.Unit * step
			for i, mp in mates do
				W.heroes[mp].pos = hero.pos + Vector3.new(i * 4 - 6, 0, 3)
			end
			return (p - hero.pos).Magnitude <= r
		end
		local function trackEnemies(run: any): { any }
			local list = {}
			for _, t in run.tracks do
				for id in t.enemies or {} do
					local e = W.enemies[id]
					if e and e.alive and not e.held then
						table.insert(list, e)
					end
				end
			end
			return list
		end
		local function nearest(list: { any }): (any, number)
			local best, bd = nil, math.huge
			for _, e in list do
				local d = (Vector3.new(e.x, e.y, e.z) - hero.pos).Magnitude
				if d < bd then
					best, bd = e, d
				end
			end
			return best, bd
		end
		local fighting = false
		local function hit(e: any)
			fighting = true
			out.firstHit = out.firstHit or (W.clock - start)
			e.health -= dps * dt
			if e.health <= 0 and e.alive then
				W.Enemy.kill(e.id)
			end
		end
		local function strike(h: any)
			fighting = true
			out.firstHit = out.firstHit or (W.clock - start)
			h.hp -= PACE.hits * party * dt
			if h.hp <= 0 and not h.broke then
				h.broke = true
				h.onBroken(1)
			end
		end
		while W.clock < limit do
			W.run(dt)
			local run = W.Mission.runOf(player)
			if not run then
				break
			end
			if run.done then
				out.finished = true
				break
			end
			if run.stage ~= stage or run.leg ~= leg then
				if out.stages[nStage] then
					out.stages[nStage].t1 = W.clock
				end
				stage, stageAt, leg = run.stage, W.clock, run.leg
				nStage += 1
				local kinds = {}
				for _, t in run.tracks do
					table.insert(kinds, t.st and t.st.kind or "none")
				end
				out.stages[nStage] =
					{ kind = table.concat(kinds, "+"), t0 = W.clock, stage = stage, leg = leg }
			elseif out.stages[nStage] and out.stages[nStage].kind == "" and next(run.tracks) then
				-- (a leg's first stage: its tracks come after the trip in)
				local kinds = {}
				for _, t in run.tracks do
					table.insert(kinds, t.st and t.st.kind or "none")
				end
				out.stages[nStage].kind = table.concat(kinds, "+")
			end
			-- the robots close in on the party
			local foes = trackEnemies(run)
			out.peak = math.max(out.peak or 0, #foes)
			for _, e in foes do
				if not e.scripted and e.kind ~= "Turret" then
					local d = hero.pos - Vector3.new(e.x, e.y, e.z)
					local dist = d.Magnitude
					if dist < PACE.aggro and dist > 10 then
						local s = math.min(dist - 10, PACE.robot * dt)
						e.x += d.Unit.X * s
						e.y += d.Unit.Y * s
						e.z += d.Unit.Z * s
					end
				end
			end
			fighting = false
			local scene = false
			local foe, fd = nearest(foes)
			for _, t in run.tracks do
				local st = t.st
				if not st or t.done then
					continue
				end
				local k = st.kind
				local l = run.layout
				if k == "scene" or (k == "talk" and t.talkAt) then
					scene = true -- a camera beat, or a talk's lines playing
				elseif k == "choice" then
					scene = true
					if t.asked then
						askedAt[t] = askedAt[t] or W.clock
						if W.clock - askedAt[t] >= PACE.read then
							askedAt[t] = math.huge
							Wk.answer(W, player, option or 1)
						end
					end
				elseif foe and fd <= PACE.shoot then
					hit(foe) -- anything in reach is fought first, whatever the step
				elseif k == "defeat" or k == "twin" or k == "chase" or k == "fake" or k == "boss" then
					local target = foe
					if k == "boss" and t.fb and t.fb.cells and t.fb.cells.left > 0 then
						for _, h in t.fb.cells.list do
							if not h.broke then
								if go(h.pos, PACE.melee) then
									strike(h)
								end
								break
							end
						end
						target = nil
					end
					if target then
						if
							go(Vector3.new(target.x, target.y, target.z), PACE.shoot - 2, nil, k == "chase")
						then
							hit(target)
						end
					end
				elseif k == "warframe" then
					local wf = t.wf
					if wf and not wf.over then
						local sim = wf.sim
						if go(Vector3.new(sim.x, sim.y, sim.z), 35) then
							fighting = true
							out.firstHit = out.firstHit or (W.clock - start)
							local key = if sim.shield > 0 then sim.cfg.shield.key else "body"
							local d = W.BossSim.damage(sim, key, dps * dt)
							if d == 0 then
								for i, ob in sim.objectives do
									if ob.alive then
										W.BossSim.damage(sim, "obj" .. i, dps * dt)
										break
									end
								end
							end
						end
					end
				elseif k == "break" then
					-- (the marker's pick: the nearest target standing, MissionRules.nearest)
					local best, bd = nil, math.huge
					for _, h in t.things do
						if type(h) == "table" and h.onBroken and not h.broke and h.pos then
							local d = (h.pos - hero.pos).Magnitude
							if d < bd then
								best, bd = h, d
							end
						end
					end
					if best and go(best.pos, PACE.melee) then
						strike(best)
					end
				elseif k == "hold" then
					local best, bd = nil, math.huge
					for i, p in t.points do
						local d = (v3(p) - hero.pos).Magnitude
						if t.held[i] < st.seconds and d < bd then
							best, bd = p, d
						end
					end
					if best then
						go(v3(best, 2), (st.radius or 10) - 3)
					end
				elseif k == "reach" then
					local p = l.points[st.at]
					if p then
						go(v3(p, 2), 2)
					end
				elseif k == "talk" or k == "find" then
					for i, e in t.prompts or {} do
						if k == "talk" or (t.found and not t.found[i]) then
							if go(v3(e.at, 2), 8) then
								held[e] = (held[e] or 0) + dt
								if held[e] >= (if k == "find" then st.seconds or 0 else 0) then
									e.fn(player)
								end
							end
							break
						end
					end
				elseif k == "carry" then
					local best, bd = nil, math.huge
					for _, c in t.people or {} do
						if c.state == "stuck" then
							local d = if carrying[c] then -1 else (c.home - hero.pos).Magnitude
							if d < bd then
								best, bd = c, d
							end
						end
					end
					local c = best
					if c and carrying[c] then
						local to = l.points[st.to or "spawn"]
						if go(v3(to, 2), 8, PACE.carry) then
							c.state = "safe"
							c.onSafe(hero, nil)
						end
					elseif c and go(c.home, 6) then
						carrying[c] = true
					end
				end
			end
			if foe and fd <= PACE.near then
				fighting = true
			end
			-- (polish pass 9) the story stretch: camera beats, talks (the walk to them too) and choice cards with no
			-- fight and no other goal in between
			local story = not fighting
			for _, t in run.tracks do
				local k = t.st and not t.done and t.st.kind
				if k and k ~= "scene" and k ~= "talk" and k ~= "choice" then
					story = false
				end
			end
			if story then
				if passive == 0 then
					local s = out.stages[nStage]
					passiveKind = string.format("%d:%s", stage, s and s.kind or "?")
				end
				passive += dt
				if passive > out.passive then
					out.passive, out.passiveAt = passive, passiveKind
				end
			else
				passive = 0
			end
			if scene or fighting then
				quiet = 0
				quietAt = W.clock
			else
				if quiet == 0 then
					local s = out.stages[nStage]
					quietKind = string.format(
						"%s%d:%s",
						if leg then "L" .. leg .. "." else "",
						stage,
						s and s.kind or "?"
					)
				end
				quiet = W.clock - quietAt
				local cur = out.stages[nStage]
				if cur then
					cur.quiet = (cur.quiet or 0) + dt
				end
				if quiet > out.longest then
					out.longest, out.longestAt, out.longestT = quiet, quietKind, quietAt - start
				end
			end
			if W.clock - stageAt > 400 then
				out.stuck = "stage "
					.. stage
					.. " stalled ("
					.. (out.stages[nStage] and out.stages[nStage].kind or "?")
					.. ")"
				break
			end
		end
		if out.stages[nStage] and not out.stages[nStage].t1 then
			out.stages[nStage].t1 = W.clock
		end
		out.total = W.clock - start
		-- the fight's size: every robot's health (bosses apart) in seconds of one hero's damage, and the boss's
		out.foeSeconds, out.bossSeconds = 0, 0
		for _, e in W.enemies do
			local def = Config.Enemies[e.kind]
			local secs = e.maxHealth / heroDps(level)
			if def and (def.boss or def.miniBoss or def.fake or e.hpMult and e.hpMult > 2.5) then
				out.bossSeconds += secs
			else
				out.foeSeconds += secs
			end
		end
		for _, e in W.log do
			if e.name == "MissionResult" and e.player == player then
				out.result = e.data
			end
		end
		return out
	end

	-- the task forces and the Nemesis Showdown, as pace() customs (a Showdown is built the way NemesisService does)
	local function customs(): { any }
		local list = {}
		local TF = Config.TaskForce
		for i, tf in TF.list do
			table.insert(list, {
				id = "TF " .. tf.id,
				side = tf.side or "hero",
				level = TF.floor,
				minutes = TF.legMinutes * #tf.legs,
				enter = function(W, players)
					return W.Mission.enterTaskForce(players, i)
				end,
			})
		end
		local N = Config.Nemesis
		local SD = N.showdown
		local level = 15
		table.insert(list, {
			id = "Showdown",
			side = "hero",
			level = level,
			minutes = SD.minutes,
			enter = function(W, players)
				return W.Mission.enterCustom(players, {
					custom = true,
					showdown = true,
					id = "Showdown",
					num = SD.num,
					name = "Nemesis",
					layout = SD.layout,
					minLevel = level,
					minutes = SD.minutes,
					steps = {
						{
							kind = "defeat",
							squads = { { N.ambush.kinds[1], SD.adds }, { N.ambush.kinds[2], SD.adds } },
							text = "Beat its robots",
						},
						{
							kind = "boss",
							enemy = N.body,
							hpMult = N.hpMult.solo * (SD.hpMult or 1),
							text = "Showdown: Nemesis",
						},
					},
				})
			end,
		})
		return list
	end

	local placePath = T.place
	local CAP = 45 -- the longest stretch with no fight, no scene and no choice, any mission, solo or a squad of 3

	-- every mission, task force and Showdown at the pace, once (the report and the tests read the same walks)
	local results: any = nil
	local function sweep(): { any }
		if results then
			return results
		end
		results = {}
		for num, m in S.missions do
			if m.opening then
				continue
			end
			for _, side in { "hero", "villain" } do
				for _, n in { 1, 3 } do
					table.insert(
						results,
						{ id = m.id, num = num, side = side, n = n, r = pace(num, side, n) }
					)
				end
			end
		end
		for _, c in customs() do
			for _, n in { 1, 3 } do
				table.insert(results, {
					id = c.id,
					side = c.side,
					n = n,
					custom = c,
					r = pace(#S.missions + 1, c.side, n, 1, c),
				})
			end
		end
		return results
	end

	local function line(row: any): string
		local r = row.r
		local kinds = {}
		for i = 1, #r.stages do
			local st = r.stages[i]
			table.insert(kinds, string.format("%s %.0f/%.0f", st.kind, (st.t1 or 0) - st.t0, st.quiet or 0))
		end
		return string.format(
			"%-17s %-7s %dp %.0fs quiet %.0fs @%s t%.0f story %.0fs @%s hit %.1f robots %d peak %d foes %.0fs boss %.0fs%s%s\n      %s",
			row.id,
			row.side,
			row.n,
			r.total,
			r.longest,
			r.longestAt,
			r.longestT or 0,
			r.passive or 0,
			r.passiveAt or "",
			r.firstHit or -1,
			r.robots,
			r.peak or 0,
			r.foeSeconds or 0,
			r.bossSeconds or 0,
			if r.stuck then " STUCK " .. r.stuck else "",
			if #r.errors > 0 then " ERR " .. r.errors[1] else "",
			table.concat(kinds, " | ")
		)
	end

	if process.env.PACE_REPORT and placePath then
		test("Polish pass 8 report: every story mission at a hero's pace", function()
			for _, row in sweep() do
				print(line(row))
			end
		end)
	end

	-- #0 the pinned cap: every story mission, both sides, solo and in a squad of 3, and both task forces and the
	-- Showdown, play to their result card at the pace with no quiet stretch over CAP seconds, and the first story
	-- mission lands its first hit inside 30 s of the trip in
	test("Polish pass 8 #0: every mission's longest downtime stays under the cap", function()
		if not placePath then
			return
		end
		local n = 0
		for _, row in sweep() do
			local r = row.r
			local name = string.format("%s %s x%d", row.id, row.side, row.n)
			n += 1
			check(r.stuck == nil, name .. ": " .. tostring(r.stuck))
			check(r.finished == true, name .. ": the result card comes")
			check(#r.errors == 0, name .. ": no script errors: " .. (r.errors[1] or ""))
			check(
				r.longest <= CAP,
				string.format("%s: longest downtime %.0f s (cap %d) at %s", name, r.longest, CAP, r.longestAt)
			)
			if row.id == "Safehouse" then
				check(
					r.firstHit ~= nil and r.firstHit < 30,
					string.format("%s: the first hit at %.1f s (under 30)", name, r.firstHit or -1)
				)
			end
		end
		check(n >= 70, "every mission walked solo and as a squad (" .. n .. ")")
	end)

	-- #17 a task force plays every leg's steps (legs 2 on were read as story missions and ran out at once)
	test("Polish pass 8 #17: every task force leg plays its steps", function()
		if not placePath then
			return
		end
		local src = fs.readFile("src/server/Services/MissionService.luau")
		local at = string.find(src, "nextLeg = function", 1, true) or 0
		local leg = string.sub(src, at, at + 2400)
		check(string.find(leg, "leg.custom = true", 1, true) ~= nil, "nextLeg marks the leg as a custom run")
		for _, row in sweep() do
			local c = row.custom
			if c and string.sub(row.id, 1, 3) == "TF " then
				local tf = nil
				for _, t in Config.TaskForce.list do
					if "TF " .. t.id == row.id then
						tf = t
					end
				end
				local want = 0
				for _, l in tf.legs do
					want += #l.steps
				end
				local played = 0
				for _, st in row.r.stages do
					if st.kind ~= "" and st.kind ~= "none" then
						played += 1
					end
				end
				check(
					played >= want,
					string.format("%s x%d: %d of %d leg steps played", row.id, row.n, played, want)
				)
			end
		end
	end)

	-- every story step for a side, its branches too
	local function allSteps(m: any, side: string): { any }
		local out = table.clone(m[side] or {})
		for _, st in (m.branches and m.branches[side]) or {} do
			table.insert(out, st)
		end
		return out
	end

	-- #1 every tracker line says what to do in 40 characters or fewer (the HUD's tracker on a phone), story steps for
	-- both sides, their branches and the task forces' steps
	test("Polish pass 8 #1: every step's tracker line is 40 characters or fewer", function()
		local n, long = 0, {}
		for _, m in S.missions do
			for _, side in { "hero", "villain" } do
				for _, st in allSteps(m, side) do
					if st.kind ~= "scene" and st.kind ~= "branch" and st.kind ~= "none" then
						local t = StoryPlan.text(st, side)
						n += 1
						if #t > 40 or #t == 0 then
							table.insert(long, m.id .. ": " .. t)
						end
					end
				end
			end
		end
		for _, tf in Config.TaskForce.list do
			for _, l in tf.legs do
				for _, st in l.steps do
					n += 1
					if #(st.text or "") > 40 then
						table.insert(long, tf.id .. ": " .. st.text)
					end
				end
			end
		end
		check(n > 150, "tracker lines checked (" .. n .. ")")
		check(#long == 0, #long .. " lines over 40: " .. (long[1] or ""))
	end)

	-- #14-#16 the marker of a step done in any order leads to the nearest spot left
	test("Polish pass 8 #14-#16: hold rings, break targets and people to carry: the nearest first", function()
		local MissionRules = require("../src/shared/MissionRules")
		local list = { { 100, 0, 0 }, { 10, 0, 5 }, { -50, 0, 0 } }
		check(MissionRules.nearest(list, { 0, 0, 0 }) == list[2], "the nearest of three")
		check(MissionRules.nearest(list, { -60, 40, 0 }) == list[3], "flat distance (height left out)")
		check(MissionRules.nearest(list, nil) == list[1], "no position: the list's first")
		check(MissionRules.nearest({}, { 0, 0, 0 }) == nil, "none left: nil")
		local src = fs.readFile("src/server/Services/MissionService.luau")
		local at = string.find(src, "stepTarget = function", 1, true) or 0
		local body = string.sub(src, at, (string.find(src, "\nend\n", at, true) or at))
		local _, uses = string.gsub(body, "nearestTo%(run, player, left%)", "")
		check(uses == 3, "the hold, break and carry markers use it (" .. uses .. ")")
	end)

	-- #2-#13 the walks: a find's spots in walking order, carries and the moved sets short
	test("Polish pass 8 #2-#13: find spots in walking order, short carries", function()
		local PocketLayout = require("../src/shared/PocketLayout")
		local function d(a: any, b: any): number
			return math.sqrt((a[1] - b[1]) ^ 2 + (a[3] - b[3]) ^ 2)
		end
		local function path(from: any, list: { any }, n: number?): number
			local p, total = from, 0
			for i = 1, n or #list do
				total += d(p, list[i])
				p = list[i]
			end
			return total
		end
		local function best(from: any, list: { any }): number
			local b = math.huge
			local function rec(a: { any }, k: number)
				if k == 0 then
					b = math.min(b, path(from, a))
					return
				end
				for i = 1, k do
					a[i], a[k] = a[k], a[i]
					rec(a, k - 1)
					a[i], a[k] = a[k], a[i]
				end
			end
			rec(table.clone(list), #list)
			return b
		end
		-- left as found: Hero Hall's cores lie at their own gates and each line names its gatekeeper; The Line's film,
		-- Stolen Light's office and the crossroads' relays are within 75 studs of their best order
		local LEFT = { cores = true, film = true, office = true, relays = true }
		local layouts, bad, n = {}, {}, 0
		for num, m in S.missions do
			if m.opening then
				continue
			end
			local l = layouts[m.layout] or PocketLayout.build(Config, 1, m.layout)
			layouts[m.layout] = l
			for _, side in { "hero", "villain" } do
				for o = 1, 2 do
					local ch = {}
					for _, c in S.choices do
						ch[c.num] = o
					end
					local at = l.points.spawn
					for _, st in StoryPlan.steps(Config, num, side, ch) do
						local k = st.kind
						if k == "find" and not st.at and not st.keepFake then
							local list = {}
							for i = 1, st.points or 1 do
								table.insert(list, l.lists[st.list or "clues"][i])
							end
							n += 1
							local cur, b = path(at, list), best(at, list)
							if not LEFT[st.list] and cur > b * 1.25 and cur - b > 60 then
								table.insert(
									bad,
									string.format("%s %s %s %.0f (best %.0f)", m.id, side, st.list, cur, b)
								)
							end
							at = list[#list]
						elseif k == "carry" then
							at = l.points[st.to or "spawn"]
						elseif k ~= "scene" and k ~= "choice" and k ~= "none" then
							at = (st.at and l.points[st.at]) or (st.room and l.lists.rooms[st.room]) or at
							if k == "boss" or k == "fake" or k == "twin" then
								at = l.points[st.at or "boss"] or at
							end
						end
					end
				end
			end
		end
		check(n > 30, "find steps checked (" .. n .. ")")
		check(#bad == 0, #bad .. " find lists out of walking order: " .. (bad[1] or ""))
		-- the carries there and back, and the moved sets' walks (studs, flat)
		local function carry(layout: string, listName: string, to: string): number
			local l = layouts[layout] or PocketLayout.build(Config, 1, layout)
			local total = 0
			for _, p in l.lists[listName] do
				total += 2 * d(p, l.points[to])
			end
			return total
		end
		local captives = carry("core", "captives", "exit")
		check(captives <= 760, string.format("Become One's carry %.0f studs (was 1,480)", captives))
		local pods = carry("vault", "pods", "exit")
		check(pods <= 700, string.format("Taken's carry %.0f studs (was 870)", pods))
		local core = layouts.core or PocketLayout.build(Config, 1, "core")
		check(path(core.points.spawn, core.lists.taps) <= 300, "The Core's taps in a short line (was 530)")
		for _, q in core.lists.captives do
			check(d(q, core.points.boss) >= 85, "a captive's machine stays off Crane's 85-stud floor")
		end
		for _, q in core.lists.taps do
			check(d(q, core.points.boss) >= 85, "a tap stays off Crane's 85-stud floor")
		end
		local g = layouts.grounds or PocketLayout.build(Config, 1, "grounds")
		check(path(g.points.gate, g.lists.caches) <= 360, "the Old Grounds' caches down one side (was 640)")
		check(path(g.points.ring, g.lists.tech) <= 400, "the old Spark tech down the other (was 650)")
		local a = layouts.archive or PocketLayout.build(Config, 1, "archive")
		check(path(a.lists.scanners[3], a.lists.stacks) <= 310, "the Archive's stacks in one wing (was 750)")
		check(path(a.points.console, a.lists.drives) <= 260, "the Archive's drives in the other (was 710)")
	end)

	-- #18 #19 boss health: the task forces' foreman and the Showdown's nemesis inside the story bosses' solo band
	test("Polish pass 8 #18 #19: task force and Showdown bosses fight like story bosses", function()
		local BossCinema = require("../src/shared/BossCinema")
		local B = Config.Cinema.boss.solo
		local TF = Config.TaskForce
		for _, tf in TF.list do
			for _, l in tf.legs do
				for _, st in l.steps do
					if st.kind == "boss" then
						local secs = BossCinema.soloSeconds(Config, st.enemy, TF.floor, st.hpMult or 1, false)
						check(
							secs >= B.min and secs <= B.max,
							string.format("%s's %s: %.0f s solo at level %d", tf.id, st.enemy, secs, TF.floor)
						)
					end
				end
			end
		end
		local N = Config.Nemesis
		for _, level in { N.minLevel, 15, 20 } do
			local secs =
				BossCinema.soloSeconds(Config, N.body, level, N.hpMult.solo * N.showdown.hpMult, false)
			check(
				secs >= B.min and secs <= B.max,
				string.format("the Showdown's nemesis: %.0f s solo at level %d", secs, level)
			)
		end
		local src = fs.readFile("src/server/Services/NemesisService.luau")
		check(
			string.find(src, "NemesisMath.hpMult(N, false, st.rank) * (SD.hpMult or 1)", 1, true) ~= nil,
			"the Showdown's step reads it"
		)
	end)

	-- #20 the first-clear Renown extra goes to Hero Hall, not Act 3's shortest mission; the story's total is kept
	test("Polish pass 8 #20: first-clear Renown follows the mission's length", function()
		local total, by = 0, {}
		for _, m in S.missions do
			total += m.renown or 0
			by[m.id] = m.renown
		end
		check(total == 4100, "the story's first-clear Renown is unchanged (" .. total .. ")")
		check(by.UneasyTruce == nil and by.HeroHall == 900, "Hero Hall pays it, Uneasy Truce does not")
	end)

	-- #21 the villain's first story mission has robots to fight: a scanner drone by each relay
	test("Polish pass 8 #21: the villain's Safehouse relays are guarded", function()
		local m = S.missions[2]
		local st = m.villain[2]
		check(st.kind == "break" and st.list == "relays", "the relay step")
		check(st.guards ~= nil and st.guards[2] * st.points >= 3, "a guard at each relay")
		check(st.dmg ~= nil and st.dmg <= 0.6, "hitting as softly as the hero's drones")
	end)

	return { pace = pace, PACE = PACE, sweep = sweep }
end
