-- The ninth polish pass (2026-11-23; nate: "missions glitchy", "player takes too much damage", "choices don't
-- matter", "the player has eyes"; pillars: the first 30 seconds fun with no tutorial, no boring downtime, every action
-- satisfying, mobile players matter): a brand new hero's first 30 minutes on a phone, in the missions lane's areas
-- (powers, movement, combat, robots, bosses, story missions, unlocks, PvP zones). Pass 8's paced walk plays every
-- mission on the real MissionService; this pass adds its story stretch (camera beats, talks and choice cards with no
-- fight and no other goal between them) and holds every mission to about 45 s of it. The list is notes/Polish
-- Pass.md ("Ninth pass"). Called from tests/run.luau:
--   require("./polish_pass9_test")({ test = test, check = check, Config = Config, place = ..., pass8 = ... })
-- ONLY="Polish pass 9" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local StoryPlan = require("../src/shared/StoryPlan")
	local CinemaPlan = require("../src/shared/CinemaPlan")
	local MissionRules = require("../src/shared/MissionRules")
	local Formulas = require("../src/shared/Formulas")
	local PocketLayout = require("../src/shared/PocketLayout")
	local S = Config.Story
	local placePath = T.place
	local P8 = T.pass8

	local function has(path: string, needle: string): boolean
		return string.find(fs.readFile(path), needle, 1, true) ~= nil
	end
	local function byId(id: string): (number, any)
		for n, m in S.missions do
			if m.id == id then
				return n, m
			end
		end
		error("no mission " .. id)
	end
	-- a mission's camera beats in order: the first line's text of each (the seen bits count them in this order)
	local function beats(id: string): { string }
		local _, m = byId(id)
		local out = {}
		for _, st in m.hero do
			if st.kind == "scene" then
				local l = st.lines[1]
				table.insert(out, l.text or l.hero or "?")
			end
		end
		return out
	end

	-- #1-#7 the story stretch: every mission, both sides, solo and in a squad of 3, no more than CAP seconds of camera
	-- beats, talks and choice cards without a fight or another goal; the Safehouse still lands its first hit inside
	-- 30 s, Uneasy Truce's hero side and Confession inside 50 (99 and 58 before)
	local CAP = 47
	test("Polish pass 9 #1-#7: no mission runs more than about 45 s of scenes without a fight", function()
		if not (placePath and P8) then
			return
		end
		local n, worst, worstAt = 0, 0, ""
		for _, row in P8.sweep() do
			local r = row.r
			if row.custom then
				continue
			end
			n += 1
			local name = string.format("%s %s x%d", row.id, row.side, row.n)
			check(r.finished == true, name .. ": the result card comes")
			check(
				r.passive <= CAP,
				string.format(
					"%s: %.0f s of story with no fight (cap %d) at %s",
					name,
					r.passive,
					CAP,
					r.passiveAt
				)
			)
			if r.passive > worst then
				worst, worstAt = r.passive, name
			end
			if row.id == "Safehouse" then
				check(r.firstHit ~= nil and r.firstHit < 30, name .. ": the first hit inside 30 s")
			end
			if (row.id == "UneasyTruce" and row.side == "hero") or row.id == "Confession" then
				check(
					r.firstHit ~= nil and r.firstHit < 50,
					string.format("%s: the first fight at %.0f s (under 50)", name, r.firstHit or -1)
				)
			end
		end
		check(n >= 64, "every story mission walked (" .. n .. ")")
		print(string.format("  pass 9: the longest story stretch %.0f s (%s)", worst, worstAt))
	end)

	-- #1-#7 the moves keep the story: the camera beats in their order (their seen bits), shared on both sides at the
	-- same stage, and the steps each scene leads into
	test(
		"Polish pass 9 #1-#7: camera beats keep their order and seen bits; both sides stay in step",
		function()
			local want = {
				-- (tone pass, 2026-12-25: an opening says one line fewer, so two of these start on their second line)
				Safehouse = { "Stay close.", "The Vigil protects this city", "A real name." },
				Confession = { "Brightwood Park", "It wasn't an accident", "" },
				UneasyTruce = {
					"Crane is taking Sparks",
					"We share what we know",
					"You've followed the Chairman",
					"",
				},
				TheCore = {
					"The top of Crane Tower.",
					"It's not working.",
					"Patch. Rookie.",
					"...He's gone.",
					"",
				},
			}
			for id, list in want do
				local got = beats(id)
				check(#got == #list, string.format("%s: %d camera beats (%d)", id, #list, #got))
				for i, prefix in list do
					check(
						prefix == "" or string.sub(got[i] or "", 1, #prefix) == prefix,
						string.format("%s beat %d is still '%s' (%s)", id, i, prefix, got[i] or "none")
					)
				end
			end
			-- the seen bits: the k-th camera beat of a mission keeps bit base + k - 1 (CinemaPlan.sceneBit counts beats)
			for _, id in { "Safehouse", "Confession", "StolenLight", "UneasyTruce", "TheCore", "BecomeOne" } do
				local num, m = byId(id)
				local k = 0
				for i, st in m.hero do
					check(#m.hero == #m.villain, id .. ": both lists one per stage")
					if st.kind == "scene" then
						k += 1
						-- (Become One's two endings are each side's own beat at one stage)
						check(
							rawequal(st, m.villain[i]) or (st.comic ~= nil and m.villain[i].kind == "scene"),
							string.format("%s stage %d: one shared camera beat", id, i)
						)
						check(
							CinemaPlan.sceneBit(Config, num, i) == CinemaPlan.missionBit(Config, num, k),
							string.format("%s beat %d keeps its bit", id, k)
						)
					end
				end
			end
			-- what moved
			local _, truce = byId("UneasyTruce")
			local kinds = {}
			for _, st in truce.hero do
				table.insert(kinds, st.kind)
			end
			check(
				table.concat(kinds, ",") == "scene,branch,talk,defeat,scene,scene,chase,talk,choice,scene",
				"Truce: Lodestar, the hunters, the table, the mask, the drone, Vanta's terms ("
					.. table.concat(kinds, ",")
					.. ")"
			)
			check(truce.hero[3].at == "lodestarIn", "Truce: Lodestar waits by the spawn")
			local roofs = PocketLayout.build(Config, 1, "rooftops")
			local p, sp = roofs.points.lodestarIn, roofs.points.spawn
			check(
				p ~= nil and math.abs(p[1] - sp[1]) + math.abs(p[3] - sp[3]) <= 30,
				"a few steps from the spawn"
			)
			local _, core = byId("TheCore")
			check(
				core.hero[4].kind == "scene"
					and core.hero[5].kind == "defeat"
					and core.hero[6].kind == "scene",
				"The Core: the guards stand between the shield beat and the sacrifice"
			)
			check(
				#core.hero[5].text <= 40 and #StoryPlan.text(core.hero[5], "villain") <= 40,
				"its lines fit the tracker"
			)
			local _, conf = byId("Confession")
			check(
				conf.hero[3].kind == "hold"
					and conf.villain[3].kind == "defeat"
					and conf.hero[4].kind == "scene",
				"Confession: the hunters cut in before the truth"
			)
			local _, light = byId("StolenLight")
			local v2 = light.villain[2]
			local plain = 0 -- (polish pass 10: the radio also has pick lines, `when`, for one pick each)
			for _, l in v2.radio do
				if l.when == nil then
					plain += 1
				end
			end
			check(
				v2.kind == "defeat" and plain == 3,
				"Stolen Light: the runner's news on the radio in a fight"
			)
			check(v2.dmg ~= nil and v2.dmg <= S.waveCap.dmg, "at the story's soft hits")
			local fall = nil
			for _, st in S.missions[byId("BecomeOne")].hero do
				if
					st.kind == "scene"
					and st.lines[1].who == "crane"
					and string.find(st.lines[1].text, "burning up", 1, true)
				then
					fall = st
				end
			end
			check(
				fall ~= nil and StoryPlan.sceneSeconds(Config, fall) <= 12,
				"Become One: Crane's fall is its lines' length"
			)
		end
	)

	-- #3 #4 the Safehouse: no door step done as it starts; Lodestar's lesson after the tunnel fight, by the door into the
	-- old security line (it came after the line: the lesson, the offer, the choice and the reply ran 62 s)
	test("Polish pass 9 #3 #4: the Safehouse's lesson before the security line, no door step", function()
		local m = S.missions[2]
		for _, side in { "hero", "villain" } do
			local kinds = {}
			for _, st in m[side] do
				table.insert(kinds, st.kind)
				check(st.text ~= "Reach the safehouse door", side .. ": no door step")
			end
			check(
				table.concat(kinds, ",")
					== (if side == "hero" then "scene,defeat" else "scene,break")
						.. ",talk,reach,scene,choice,scene,find",
				side .. ": " .. table.concat(kinds, ",")
			)
		end
		local l = PocketLayout.build(Config, 1, "dungeon")
		local lesson = l.points[m.hero[3].at]
		check(lesson ~= nil and lesson[1] < -60, "the lesson is in the first room, before the dividing wall")
		check(
			lesson ~= nil and math.abs(lesson[1] - l.lists.rooms[1][1]) < 70,
			"a short walk from the tunnel fight"
		)
		local lines = m.hero[3].lines
		check(string.find(lines[3].hero, "turrets", 1, true) ~= nil, "Patch points at the turrets next")
	end)

	-- #8 a step's own `dmg` stays at or under the story's soft share: seven were 0.6 from when the share was 0.7, so the
	-- Safehouse's first fight (where nate died six times) and every choice's ambush hit 20% harder than a normal step
	test("Polish pass 9 #8: no story squad hits harder than the story's share", function()
		local n = 0
		local cap = S.waveCap.dmg
		for _, m in S.missions do
			local lists = { m.hero or {}, m.villain or {} }
			for _, b in (m.branches and m.branches.hero) or {} do
				table.insert(lists, { b })
			end
			for _, b in (m.branches and m.branches.villain) or {} do
				table.insert(lists, { b })
			end
			for _, list in lists do
				for _, st in list do
					local k = st.kind
					if
						st.dmg
						and (
							k == "defeat"
							or k == "break"
							or k == "hold"
							or k == "reach"
							or k == "find"
							or k == "carry"
						)
					then
						n += 1
						check(
							st.dmg <= cap,
							string.format("%s %s: %.2f (share %.2f)", m.id, st.text or k, st.dmg, cap)
						)
					end
				end
			end
		end
		check(n >= 8, "squads with their own share checked (" .. n .. ")")
		check(S.missions[2].hero[2].dmg < cap, "the Safehouse's tunnel fight is softer than a normal step")
	end)

	-- #9 a reach step's turrets (Most Wanted's roofs) hit at the story's share, like every other story robot
	test("Polish pass 9 #9: reach-step turrets hit at the story's share", function()
		check(
			has(
				"src/server/Services/MissionService.luau",
				'"Turret", v3(p), { dmg = st.dmg or Config.Story.waveCap.dmg }'
			),
			"MissionService gives them the share"
		)
	end)

	-- #10 an event's robots stand at the server's median level: a hero far below takes their hits as from robots a few
	-- levels above its own (the world boss already caps its hits on new heroes)
	test("Polish pass 9 #10: event robots hit a far-below hero at about its own level", function()
		local G = Config.Events.newHero
		check(G ~= nil and G.gap >= 3 and G.gap <= 8, "a gap of a few levels")
		local s = Config.Enemies.scale
		local function at(level: number): number
			return s.dmgBase + s.dmgPerLevel * level
		end
		-- a level 3 hero, a level 20 event robot's 50 a hit
		local hit = Formulas.gapDamage(Config, at(20), 20, 3, G)
		check(
			math.abs(hit - at(3 + G.gap)) < 1e-6,
			string.format("lands as a level %d robot's (%.0f)", 3 + G.gap, hit)
		)
		check(hit / at(20) < 0.5, string.format("under half the hit (%.0f%%)", hit / at(20) * 100))
		check(Formulas.gapDamage(Config, 40, 12, 12 - G.gap, G) == 40, "within the gap: as it is")
		check(Formulas.gapDamage(Config, 40, 20, 3, nil) == 40, "no rule: as it is")
		check(
			has("src/server/Services/EventService.luau", "EnemyService.capGap(id)"),
			"EventService marks its robots"
		)
		local es = fs.readFile("src/server/Services/EnemyService.luau")
		check(string.find(es, "by.gapCap", 1, true) ~= nil, "EnemyService cuts their hits")
		check(
			string.find(es, "HeroService.statLevel(hero)", 1, true) ~= nil,
			"at the hero's own (sidekick) level"
		)
	end)

	-- #11 a squad member who gives up comes back beside a member still standing, not at the pocket's spawn
	test("Polish pass 9 #11: a defeated squad member comes back beside the squad", function()
		local src = fs.readFile("src/server/Services/MissionService.luau")
		local at = string.find(src, "SafehouseService.spawnOverride = function", 1, true) or 0
		local body = string.sub(src, at, at + 900)
		check(string.find(body, "not h.downed", 1, true) ~= nil, "beside a member who is up")
		check(string.find(body, "Vector3.new(4, 3, 0)", 1, true) ~= nil, "a step aside")
		check(string.find(body, "points.spawn", 1, true) ~= nil, "alone (a wipe), the spawn as before")
	end)

	-- #12 #13 chase runners (story chases and the city's rooftop chase) ease off while every hero trails them: a hero on
	-- foot (20 a second; a phone player rarely holds the sprint) used to watch a 24 runner lap the roofs
	test("Polish pass 9 #12 #13: a runner eases off while the heroes trail it", function()
		local C = S.chaseLead
		check(MissionRules.chaseSpeed(C, 24, 10) == 24, "close: its own speed")
		check(MissionRules.chaseSpeed(C, 24, C.far) == 24, "at the edge: its own speed")
		check(
			math.abs(MissionRules.chaseSpeed(C, 24, C.far * 2) - 24 * C.slow) < 1e-6,
			"twice as far: slowed"
		)
		check(math.abs(MissionRules.chaseSpeed(C, 24, 1e6) - 24 * C.slow) < 1e-6, "never slower than that")
		check(MissionRules.chaseSpeed(nil, 24, 1e6) == 24, "no rule: its own speed")
		-- a straight chase: the hero runs (no sprint), the runner 10 studs ahead at 24
		local run = Config.Move.run.speed
		for _, speed in { 22, 24, 26 } do
			local hx, rx = 0, 10
			for _ = 1, 30 * 60 do
				rx += MissionRules.chaseSpeed(C, speed, rx - hx) / 30
				hx += run / 30
			end
			check(
				rx - hx <= 40,
				string.format("a %d runner stays %.0f studs ahead of a running hero", speed, rx - hx)
			)
			-- and a sprint catches it
			local sx, tx = 0, 10
			for _ = 1, 30 * 20 do
				tx += MissionRules.chaseSpeed(C, speed, tx - sx) / 30
				sx += Config.Move.sprint.speed / 30
			end
			check(tx - sx <= 2, string.format("a sprint closes on a %d runner in 20 s", speed))
		end
		check(
			has(
				"src/server/Services/MissionService.luau",
				"MissionRules.chaseSpeed(S.chaseLead, c.speed, near)"
			),
			"story chases"
		)
		check(
			has(
				"src/server/Services/IncidentService.luau",
				"MissionRules.chaseSpeed(Config.Story.chaseLead, speed, near)"
			),
			"the city's rooftop chase"
		)
	end)

	-- #14 a hold ring counts a hero standing inside its drawn edge (the distance runs from the ring's floor point to the
	-- hero's middle, so the exact radius missed a hero near the edge); incident and event rings already gave 3 studs
	test("Polish pass 9 #14: a hold ring counts its whole drawn circle", function()
		local src = fs.readFile("src/server/Services/MissionService.luau")
		check(
			string.find(src, "st.radius + RING_SLACK, run.phase", 1, true) ~= nil,
			"the hold counts radius + slack"
		)
		check(string.find(src, "local RING_SLACK = 3", 1, true) ~= nil, "3 studs, as SiteKit's rings")
		-- a hero standing 1 stud inside a 12-stud ring: its middle is 3 studs up
		local d = math.sqrt(11 ^ 2 + 3 ^ 2)
		check(d > 11.4 and d <= 12 + 3, "inside the drawn ring counts")
	end)

	-- #15 a level up from the rookie boost often jumps two levels (3 -> 5 after the Safehouse): Patch's unlock line, the
	-- new power slot and the Contract Board line named only the new level, so a mission or slot opened at the skipped
	-- level was never told
	test("Polish pass 9 #15: a multi-level jump names what opened at every level it passed", function()
		local GuidePlan = require("../src/shared/GuidePlan")
		local story = { missions = StoryPlan.setBit(StoryPlan.setBit(0, 1), 2), pinned = 0 }
		do
			local framed = S.missions[3].minLevel
			check(
				GuidePlan.unlockAt(Config, story, framed + 1, framed - 1) == 3,
				"the jump past Framed's level names it"
			)
			check(GuidePlan.unlockAt(Config, story, framed) == 3, "a one-level up as before")
		end
		local slot3 = Config.Abilities.slotLevels[3]
		check(
			GuidePlan.powerAt(Config, slot3 + 1, slot3 - 1) ~= nil,
			"the third slot opened inside a jump is named"
		)
		check(GuidePlan.powerAt(Config, slot3) ~= nil, "and at its own level")
		check(
			GuidePlan.powerAt(Config, slot3 + 1) == GuidePlan.powerAt(Config, slot3 + 1, slot3),
			"one level: as before"
		)
		local board = Config.Contracts.board.minLevel
		check(GuidePlan.boardAt(Config, board + 2, board - 1) == "boardOpen", "the board inside a jump")
		check(GuidePlan.boardAt(Config, board + 2, board) == nil, "not again after it")
		local gc = fs.readFile("src/client/Controllers/GuideClient.luau")
		check(
			-- (polish pass 25) the unlock line is queued with the jump and read from the Journal when it is said
			string.find(gc, "lvl = data.level,", 1, true) ~= nil
				and string.find(gc, "from = from,", 1, true) ~= nil
				and string.find(gc, "GuidePlan.unlockAt(Config, st, p.lvl, p.from)", 1, true) ~= nil,
			"the radio reads the jump"
		)
	end)
end
