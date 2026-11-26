-- The sixteenth polish pass (2026-11-24; nate: "missions glitchy", the second half of the glitch hunt): pass 15's four
-- leftovers (a task force started mid-channel, a Downed hero falling out of the world, world boss pay for a hero who
-- left for a pocket, an ally's Downed ending the owner's nemesis), then the device's stuck states in the missions
-- lane's controllers (a camera shot, a held key, a movement, a marker, a card or a glow surviving a respawn, a server
-- move, a Downed or a menu). Plus nate's card (2026-11-24, "Borrowed skills hit at 80%"). One test per fix: the walks
-- run the real MissionService on tests/missions_walk_test.luau's walker, the rules run as plain data, the rest read
-- the code path that was fixed (the Studio checks are notes/Tasks.md 2290-2319).
-- The list is notes/Polish Pass.md ("Sixteenth pass"). Called from tests/run.luau:
--   require("./polish_pass16_test")({ test = test, check = check, Config = Config, place = ..., walker = ... })
-- ONLY="Polish pass 16" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local W0 = T.walker
	local fs = require("@lune/fs")
	local Vector3 = (require("@lune/roblox") :: any).Vector3
	local NemesisMath = require("../src/shared/NemesisMath")
	local BossMath = require("../src/shared/BossMath")
	local IncidentPlan = require("../src/shared/IncidentPlan")
	local AbilityRules = require("../src/shared/AbilityRules")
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
	local CL = "src/client/Controllers/"
	local MS = SV .. "MissionService.luau"

	local function players(W: any, n: number, level: number): { any }
		local list = {}
		for i = 1, n do
			local p, story = W0.newPlayer(W, "hero", level)
			p.Name, p.UserId = "P16_" .. i, i
			W.heroes[p].id = i
			W.heroes[p].mobility = "speed"
			W.heroes[p].pos = W.heroes[p].pos + Vector3.new(i * 3, 0, 0)
			story.opening = true
			table.insert(list, p)
		end
		return list
	end
	local function sent(W: any, name: string, player: any, pred: ((any) -> boolean)?): number
		local n = 0
		for _, e in W.log do
			if e.name == name and e.player == player and (not pred or pred(e.data)) then
				n += 1
			end
		end
		return n
	end

	---------------------------------------------------------------------------
	-- Pass 15's leftovers
	---------------------------------------------------------------------------

	test("Polish pass 16 #1: a task force never starts mid-fight; a member mid-fight is left out", function()
		if not T.place or not W0 then
			return
		end
		local TF = Config.TaskForce
		-- the leader casting (a channel running): refused, said so
		local W = W0.boot()
		local list = players(W, 2, TF.floor + 2)
		local fighting: { [any]: boolean } = { [W.heroes[list[1]]] = true }
		W.Hero.inCombat = function(h)
			return fighting[h] == true
		end
		local ok, why = W.Mission.enterTaskForce(list, 1)
		check(not ok and why == "combat", "the leader mid-fight: refused (" .. tostring(why) .. ")")
		check(W.Mission.runOf(list[1]) == nil, "nobody went in")
		-- a held channel with no hit for a while still counts
		fighting = {}
		W.heroes[list[1]].channel = { seq = 1 }
		local ok2, why2 = W.Mission.enterTaskForce(list, 1)
		check(not ok2 and why2 == "combat", "a channel still running: refused")
		W.heroes[list[1]].channel = nil
		-- a member mid-fight: the run starts without them
		fighting = { [W.heroes[list[2]]] = true }
		local ok3 = W.Mission.enterTaskForce(list, 1)
		check(ok3, "free leader: it starts")
		check(W.Mission.runOf(list[1]) ~= nil, "the leader is in")
		check(
			W.Mission.runOf(list[2]) == nil,
			"the member mid-fight is left out (TaskForceService tells them)"
		)
		check(#W.errors == 0, "no script errors: " .. (W.errors[1] or ""))
		check(has(MS, 'return false, "combat"'), "the fix")
		-- a Showdown or a side quest's ring still starts mid-fight (only the task force checks)
		check(has(MS, "local fighting = tf ~= nil"), "task force only")
	end)

	test(
		"Polish pass 16 #2: a server move stops a channel, a held beam and a wind-up where they were",
		function()
			local CS = SV .. "CombatService.luau"
			check(has(CS, "function CombatService.serverMoved(hero: any)"), "the stop")
			local body = src(CS)
			local a = string.find(body, "function CombatService.serverMoved", 1, true) :: number
			local seg = string.sub(body, a, a + 600)
			check(
				string.find(seg, "endChannel(hero)", 1, true) ~= nil,
				"the channel (CHANNEL_END to every device)"
			)
			check(
				string.find(seg, "CombatService.endSweep(hero, false)", 1, true) ~= nil,
				"a held beam or breath"
			)
			check(string.find(seg, "hero.windup.cancelled = true", 1, true) ~= nil, "a wind-up")
			check(string.find(seg, "endForm", 1, true) == nil, "a form goes with the body (kept)")
			check(
				has(SV .. "ThrowService.luau", "CombatService.serverMoved(hero)"),
				"on SafehouseService.Moving (every server move)"
			)
		end
	)

	test(
		"Polish pass 16 #3 #4: a Downed hero who falls out of the world is caught, in the city and a run",
		function()
			check(
				has(
					SV .. "SafehouseService.luau",
					"(hero.alive or hero.downed) and HeroService.position(hero)"
				),
				"the city's fall catch takes a Downed hero"
			)
			check(has(MS, "(h.alive or h.downed) and not h.traveling"), "the run's fall catch too")
			check(
				has(MS, "if l.onMap then Travel.fellOut(Config.World, pos.Y)"),
				"a run on the map catches a fall"
			)
			if not T.place or not W0 then
				return
			end
			-- a Downed member knocked off the pocket's floor: back at its spawn, still Downed
			local W = W0.boot()
			local list = players(W, 1, S.missions[2].minLevel + 2)
			local p = list[1]
			local story = W.Story.story(p)
			W.StoryPlan.clear(story, 1)
			local ok, why = W.Mission.enter(p, 2)
			check(ok, "entered (" .. tostring(why) .. ")")
			for _ = 1, 50 do
				W.run(0.1)
			end
			local run = W.Mission.runOf(p)
			local h = W.heroes[p]
			check(run ~= nil, "in the run")
			if not run then
				return
			end
			local l = run.layout
			h.alive, h.downed = false, true
			local placed = h.placed or 0
			h.pos = Vector3.new(h.pos.X, l.floorY - S.failsafe.lost - 50, h.pos.Z)
			for _ = 1, 20 do
				W.run(0.1)
			end
			check((h.placed or 0) > placed, "set back on the pocket's floor")
			check(h.pos.Y > l.floorY - S.failsafe.lost, "above the floor")
			check(h.downed == true, "still Downed (the count goes on)")
			check(sent(W, "Toast", p, function(d)
				return d.id == "missionBack"
			end) >= 1, "told")
			check(#W.errors == 0, "no script errors: " .. (W.errors[1] or ""))
		end
	)

	test(
		"Polish pass 16 #5: a hero who left the boss for a pocket in its first seconds is paid as the floor",
		function()
			local c = Config.Boss.contribution
			check(type(c.awayMin) == "number" and c.awayMin > 0, "awayMin")
			check(BossMath.awayTier(Config, "mvp", true, c.awayMin - 1) == "floor", "left early: the floor")
			check(BossMath.awayTier(Config, "mvp", true, c.awayMin + 1) == "mvp", "fought a while: kept")
			check(
				BossMath.awayTier(Config, "contributor", false, 1) == "contributor",
				"here at the end: kept"
			)
			check(BossMath.awayTier(Config, nil, true, 1) == nil, "no tier stays none")
			-- the pay for the floor is the floor's share, not full
			local r = BossMath.reward(Config, "floor", true)
			check(r.share == c.floor and #r.drops == 0, "the floor's 25%, no drops")
			local BS = SV .. "BossService.luau"
			check(
				has(BS, "BossMath.awayTier(Config, tiers[heroId], away, (l.away or now) - (l.since or now))"),
				"used"
			)
			check(
				has(BS, "l = { damage = 0, support = 0, objectives = 0, since = os.clock() }"),
				"first point"
			)
			check(has(BS, "l.away = l.away or at"), "when they left")
		end
	)

	test("Polish pass 16 #6: only the owner's own Downed ends a nemesis ambush", function()
		check(NemesisMath.downEnds(false, true), "the owner Downed: it gloats and goes")
		check(not NemesisMath.downEnds(false, false), "an ally Downed: it stays")
		check(not NemesisMath.downEnds(true, true), "a Showdown is a run of its own")
		local NS = SV .. "NemesisService.luau"
		check(has(NS, "NemesisMath.downEnds(e.showdown == true, e.owner == hero.player)"), "used")
		check(has(NS, 'ownerDown(hero, "leave")'), "defeated outright: it goes quietly")
		check(
			not has(NS, "for _, p in helpers(e) do\n\t\t\t\t\tif p == hero.player then"),
			"the ally loop is gone"
		)
	end)

	---------------------------------------------------------------------------
	-- The device
	---------------------------------------------------------------------------

	test("Polish pass 16 #7: the camera's shots end on a respawn and a server move", function()
		local CC = CL .. "CameraController.luau"
		check(has(CC, "function CameraController.resetShots()"), "the reset")
		local body = src(CC)
		local a = string.find(body, "function CameraController.resetShots()", 1, true) :: number
		local seg = string.sub(body, a, a + 400)
		for _, k in
			{
				"bossShot = nil",
				"cutLeft = 0",
				"blendLeft, blendCf = 0, nil",
				"orbitLeft = 0",
				"kickLeft = 0",
			}
		do
			check(string.find(seg, k, 1, true) ~= nil, k)
		end
		check(
			has(CC, "player.CharacterAdded:Connect(function()\n\t\tCameraController.resetShots()"),
			"respawn"
		)
		check(has(CC, "(rp - lastRoot).Magnitude > TELEPORT then"), "a teleport")
	end)

	test("Polish pass 16 #8: everything held lets go when Roblox's menu opens", function()
		local IC = CL .. "InputController.luau"
		check(has(IC, "UserInputService.WindowFocusReleased:Connect(letGo)"), "focus loss (pass 12) kept")
		check(has(IC, "GuiService.MenuOpened:Connect(letGo)"), "the menu")
	end)

	test("Polish pass 16 #9 #10: movement starts clean on a new body and after a server move", function()
		local MC = CL .. "MoveController.luau"
		check(
			has(MC, "\tendPhase(os.clock())\n\ttable.clear(phaseGroups)\n\tlastPos = nil"),
			"a new body: no ghost"
		)
		check(
			has(MC, "arc, meteorVel, slingAt = nil, nil, nil\n\tmoonUsed, kickChain = false, 0"),
			"no old arc"
		)
		check(has(MC, "local function serverMoved()"), "the server move")
		check(has(MC, "not trip and not fs.follow and (p0 - lastPos).Magnitude > far then"), "detected")
		check(
			has(MC, "local far = TELEPORT + (root and root.AssemblyLinearVelocity.Magnitude or 0) * dt * 2"),
			"lag"
		)
	end)

	test("Polish pass 16 #11 #12: an incident marker never outlives the server's rows", function()
		local keep = Config.Net.stateKeep or 5
		check(not IncidentPlan.stale(Config, 100, 100 + keep * 2), "rows every keep period: kept")
		check(IncidentPlan.stale(Config, 100, 100 + keep * 4 + 1), "four keep periods with none: dropped")
		local WC = CL .. "WorldClient.luau"
		check(has(WC, "IncidentPlan.stale(Config, inc.seenAt or 0, now)"), "the device prunes")
		check(has(WC, "inc.seenAt = now"), "each row")
		check(
			has(
				SV .. "IncidentService.luau",
				"local wrongSide = hero ~= nil and not IncidentPlan.sees(inc.side, hero.side)"
			),
			"a side or slot switch sends GONE"
		)
	end)

	test(
		"Polish pass 16 #13 #14 #15: no idle radio Downed, no choice card at home, no talk scene after a respawn",
		function()
			check(has(CL .. "GuideClient.luau", 'local down = player:GetAttribute("Downed") == true'), "idle")
			check(
				has(
					CL .. "StoryClient.luau",
					"(was.num or 0) ~= 0 and (m.num or 0) == 0 and StoryClient.choice then"
				),
				"the card goes home with the run"
			)
			local CN = CL .. "CinemaClient.luau"
			check(
				has(
					CN,
					"\t\tlocal s = CinemaClient.current\n\t\tif s and not s.beat then\n\t\t\tfinish(false)"
				),
				"scene"
			)
		end
	)

	test(
		"Polish pass 16 #16 #17 #18: sneak ends Downed, the charge glow follows the body, a held aim ends",
		function()
			check(
				has(
					CL .. "StealthClient.luau",
					'and not InputController.frozen and player:GetAttribute("Downed") ~= true'
				),
				"sneak"
			)
			check(has("src/client/Fx/ChargeFx.luau", "(g.num ~= num or g.hl.Adornee ~= char)"), "charge glow")
			check(
				has(
					CL .. "CombatClient.luau",
					'or (scene0 ~= nil and scene0.owner == "mission" and scene0.beat == true and not scene0.free)'
				),
				"a held skill under a mission beat"
			)
		end
	)

	test("Polish pass 16 #19 #20: a Reset stops held moves; a task force rejoin never mid-flight", function()
		local DS = src(SV .. "DeathService.luau")
		local a = string.find(DS, "local function onReset", 1, true) :: number
		local b = string.find(DS, "DeathService.combatCut(hero)\n\treturn false\nend", a, true)
		check(b ~= nil, "the plain defeat cuts")
		check(
			has(
				MS,
				"or not MissionRules.canJoin(hero, runs[player] ~= nil, false, BeaconService.traveling(hero))"
			),
			"rejoin"
		)
	end)

	---------------------------------------------------------------------------
	-- nate's card (2026-11-24): borrowed skills hit at 80%
	---------------------------------------------------------------------------

	test("Polish pass 16: a skill borrowed from another archetype hits at 80% (nate's card)", function()
		local A = Config.Abilities
		check(A.crossDamage == 0.8, "crossDamage 0.8")
		local main = "Volt"
		local home = AbilityRules.archetypeOf(Config, main)
		local cross, same, basic
		for _, row in A.list do
			local arch = row.set ~= "Weapon" and AbilityRules.archetypeOf(Config, row.set)
			if arch and row.slot == "skill" and arch ~= home then
				cross = cross or row
			elseif arch and row.slot == "skill" and arch == home and row.set ~= main then
				same = same or row
			elseif arch and row.slot == "basic" and arch ~= home then
				basic = basic or row
			end
		end
		check(cross and AbilityRules.crossMult(Config, cross, main) == 0.8, "another archetype's skill: 0.8")
		check(same and AbilityRules.crossMult(Config, same, main) == 1, "the same archetype's borrow: full")
		check(basic == nil or AbilityRules.crossMult(Config, basic, main) == 1, "never a basic")
		local own = A.list[A.defaultLoadout.basic] or nil
		check(own == nil or AbilityRules.crossMult(Config, own, main) == 1, "the main path's own")
		local CS = SV .. "CombatService.luau"
		check(has(CS, "dmg *= AbilityRules.crossMult(Config, eff, hero.startSet)"), "every hero hit")
		check(has(CS, "(hero.ranks[eff.id] or 0) > 0"), "only a learned skill (a Mimic copy is no borrow)")
		check(has("src/client/Ui/LoadoutScreen.luau", "(borrowed: %d%%)"), "the card's number says so")
		check(has("tests/balance_sim.luau", "AbilityRules.crossMult(Config, row, hero.set)"), "the sim")
	end)
end
