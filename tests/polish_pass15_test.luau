-- The fifteenth polish pass (2026-11-24; nate: "missions glitchy", and he cannot read logs, so nothing may ever
-- stall in silence): a crash, soft-lock and edge-case hunt in the missions lane's server and client code. A player
-- leaving, being Downed or defeated, fast travelling, carrying something or switching hero slots in the middle of a
-- mission step, an ambush, an event or a squad action. One test per fix; the walks run the real MissionService on
-- tests/missions_walk_test.luau's walker, the rules run as plain data, the rest read the code path that was fixed.
-- The list is notes/Polish Pass.md ("Fifteenth pass"). Called from tests/run.luau:
--   require("./polish_pass15_test")({ test = test, check = check, Config = Config, place = ..., walker = ... })
-- ONLY="Polish pass 15" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local W0 = T.walker
	local fs = require("@lune/fs")
	local Vector3 = (require("@lune/roblox") :: any).Vector3
	local NemesisMath = require("../src/shared/NemesisMath")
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

	-- a run entered by hand on the walker (as tests/mission_qa_test.luau's enterRun): the leader first
	local function enterRun(num: number, sides: { string }): (any, any, { any })
		local W = W0.boot()
		local m = S.missions[num]
		local players = {}
		for i, side in sides do
			local p, story = W0.newPlayer(W, side, m.minLevel + 2)
			p.Name, p.UserId = "P15_" .. i, i
			W.heroes[p].id = i
			W.heroes[p].mobility = "speed"
			W.heroes[p].pos = W.heroes[p].pos + Vector3.new(i * 3, 0, 0)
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
		return W, players[1], players
	end
	local function stageOf(num: number, side: string, kind: string): number
		for i, st in S.missions[num][side] do
			if st.kind == kind then
				return i
			end
		end
		return 0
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
	local function drop(W: any, p: any)
		p.Parent = nil
		W.Players.PlayerRemoving:Fire(p)
	end

	---------------------------------------------------------------------------
	-- Story missions: leaving, dropping and being Downed mid-run
	---------------------------------------------------------------------------

	test(
		"Polish pass 15 #4: the leader dropping during the fade-in still starts the party's first step",
		function()
			if not T.place or not W0 then
				return
			end
			local W, lead, players = enterRun(2, { "hero", "hero" })
			local mate = players[2]
			drop(W, lead) -- gone before the fade (0.6 s) put anyone in the pocket
			for _ = 1, 30 do
				W.run(0.1)
			end
			local run = W.Mission.runOf(mate)
			check(run ~= nil and not run.done, "the run goes on for the mate")
			check(run and run.player == mate, "the mate leads it")
			check(
				run and next(run.tracks) ~= nil,
				"and its first step is up (it waited with no step for good)"
			)
			check(sent(W, "MissionState", mate, function(d)
				return d.num == 2 and d.kind ~= nil
			end) > 0, "the mate's tracker shows the step")
			check(#W.errors == 0, "no script errors: " .. (W.errors[1] or ""))
			check(
				has(MS, "if not run.done and busy[run.pocket] == run and next(run.tracks) == nil then"),
				"the fix"
			)
		end
	)

	test(
		"Polish pass 15 #3: a choice card goes with the member who leaves; the side's next member is asked",
		function()
			if not T.place or not W0 then
				return
			end
			local W, lead, players = enterRun(2, { "hero", "hero" })
			local mate = players[2]
			for _ = 1, 20 do
				W.run(0.1)
			end
			W.Mission.jumpStage(lead, stageOf(2, "hero", "choice"))
			for _ = 1, 5 do
				W.run(0.1)
			end
			local function open(p: any): number
				return sent(W, "ChoicePrompt", p, function(d)
					return d.id > 0
				end)
			end
			check(open(lead) >= 1, "the leader is asked")
			W.Mission.leave(lead) -- LEAVE: the mate leads, the leader goes home
			for _ = 1, 20 do
				W.run(0.1)
			end
			check(W.Mission.runOf(lead) == nil, "the leader is home")
			check(sent(W, "ChoicePrompt", lead, function(d)
				return d.id == -1
			end) >= 1, "their card was taken down (it stayed up in the city)")
			check(open(mate) >= 1, "the mate is asked now")
			check(#W.errors == 0, "no script errors: " .. (W.errors[1] or ""))
		end
	)

	test(
		"Polish pass 15 #5 #6 #7: a member sent home stands up, comes back by the way in, and sees the city's boss",
		function()
			if not T.place or not W0 then
				return
			end
			-- Downed when the run ends: up at the revive's health at home (it went home kneeling and was Defeated)
			local W, lead = enterRun(2, { "hero" })
			for _ = 1, 20 do
				W.run(0.1)
			end
			local hero = W.heroes[lead]
			local Death = W.load(W.services:FindFirstChild("DeathService"))
			W.Hero.humanoid = function()
				return nil
			end
			W.Hero.applyWalkSpeed = function() end
			W.stubs.SafehouseService.visited = function()
				return {}
			end
			-- (polish pass 38) the respawn pick asks whether the scene has its own respawn
			W.stubs.SafehouseService.ownRespawn = function()
				return false
			end
			hero.maxHealth, hero.health = 500, 500
			Death.downNow(hero)
			check(hero.downed == true and not hero.alive, "Downed in the pocket")
			W.Mission.leave(lead)
			for _ = 1, 20 do
				W.run(0.1)
			end
			check(W.Mission.runOf(lead) == nil, "home")
			check(not hero.downed and hero.alive, "standing at home, not kneeling")
			check(sent(W, "DownState", lead, function(d)
				return d.revived == true
			end) >= 1, "the device is told")
			-- the city's boss state, not the pocket's idle at 0
			check(sent(W, "BossState", lead, function(d)
				return d.at == 321
			end) >= 1, "BossState home is the city's (BossService.packet)")
			check(has(MS, "BossService.packet()"), "the real packet")
			-- defeated (not Downed) when the run sends them home: the respawn reads the way they came in
			local W2, lead2 = enterRun(2, { "hero" })
			for _ = 1, 20 do
				W2.run(0.1)
			end
			local h2 = W2.heroes[lead2]
			local run2 = W2.Mission.runOf(lead2)
			local entry = run2.entries[lead2].Position
			h2.alive = false
			W2.Mission.leave(lead2)
			for _ = 1, 20 do
				W2.run(0.1)
			end
			check(
				h2.backHome ~= nil and (h2.backHome - entry).Magnitude < 0.01,
				"the respawn spot is the entry"
			)
			check(
				has(
					SV .. "SafehouseService.luau",
					"function SafehouseService.backHome(hero: any, pos: Vector3)"
				),
				"the hook"
			)
			check(
				#W.errors == 0 and #W2.errors == 0,
				"no script errors: " .. (W.errors[1] or W2.errors[1] or "")
			)
		end
	)

	---------------------------------------------------------------------------
	-- Carrying through a server move
	---------------------------------------------------------------------------

	test(
		"Polish pass 15 #1 #2: a server move sets down what the hero carries; hands full is hands full",
		function()
			local SH = SV .. "SafehouseService.luau"
			check(has(SH, "SafehouseService.Moving = Signal.new()"), "the signal")
			local body = src(SH)
			local a = string.find(body, "SafehouseService.Moving:Fire(hero)", 1, true)
			local b = string.find(body, "model:PivotTo(cf)", 1, true)
			check(a ~= nil and b ~= nil and a < b, "it fires before the body moves")
			local TS = SV .. "ThrowService.luau"
			check(
				has(TS, "SafehouseService.Moving:Connect(function(hero: any)"),
				"a car, a prop or a held robot"
			)
			local SK = SV .. "SiteKit.luau"
			check(has(SK, "SafehouseService.Moving:Connect(function(hero: any)"), "a citizen on the back")
			-- #18: never both at once
			check(
				has(TS, "elseif hero.carry or SiteKit.carrying(hero) then"),
				"no lift with a citizen on the back"
			)
			check(has(SK, "carried[hero.id] or hero.carry then"), "no rescue with a car overhead")
			-- every server move goes through place (missions, the HQ, the Crater's edge, a fall's set-down)
			for _, f in { "MissionService", "HqService", "FlagService" } do
				check(has(SV .. f .. ".luau", "SafehouseService.place("), f .. " moves heroes through place")
			end
		end
	)

	---------------------------------------------------------------------------
	-- The open world
	---------------------------------------------------------------------------

	test(
		"Polish pass 15 #8 #9 #19: a nemesis ambush: never mid-flight, gone with its owner, never in a zone",
		function()
			local N = Config.Nemesis
			local w = {
				level = 40,
				session = 1e6,
				since = math.huge,
				now = 1e12,
				readyAt = 0,
				intel = 0,
				inPocket = false,
				inSafehouse = false,
				inCrater = false,
				bossFight = false,
			}
			check(NemesisMath.canAppear(N, w), "a free hero in the street: it may come")
			w.traveling = true
			local ok, why = NemesisMath.canAppear(N, w)
			check(not ok and why == "place", "never on a fast travel's flight")
			check(NemesisMath.ownerAway(false, "mission"), "its owner in a mission: it goes")
			check(NemesisMath.ownerAway(false, "hq"), "in the HQ too")
			check(not NemesisMath.ownerAway(false, nil), "in the street it stays")
			check(not NemesisMath.ownerAway(true, "mission"), "a Showdown is a mission itself")
			check(
				has(SV .. "NemesisService.luau", "NemesisMath.ownerAway(e.showdown, owner and owner.scene)"),
				"used"
			)
			-- where it lands: the first way round that is not in a zone
			local x, z = NemesisMath.ambushSpot(0, 0, 0, 30, function(px)
				return px > 0 -- everything east is a zone
			end)
			check(x ~= nil and z ~= nil and (x :: number) <= 0, "it turns to a free way")
			check(math.abs(math.sqrt((x :: number) ^ 2 + (z :: number) ^ 2) - 30) < 1e-6, "at the ring")
			local nx = NemesisMath.ambushSpot(0, 0, 0, 30, function()
				return true
			end)
			check(nx == nil, "nowhere free: it waits")
			check(
				has(SV .. "NemesisService.luau", "FlagService.pvpZone(x, z) or SafehouseService.at("),
				"the zones"
			)
		end
	)

	test(
		"Polish pass 15 #10 #13: a fast travel's flight is never in the Crater or an event's ring",
		function()
			check(has(SV .. "FlagService.luau", "open = open and not hero.traveling"), "the Crater")
			check(
				has(SV .. "SiteKit.luau", "h.alive and not h.traveling and PhaseRules.sees"),
				"rings and pickups"
			)
			check(has(SV .. "EventService.luau", "SiteKit.heroesIn(ev.pos"), "events hold through heroesIn")
		end
	)

	test("Polish pass 15 #11 #12 #16: carries, contracts and doubles left behind", function()
		check(
			has(SV .. "UnderwaterService.luau", "pos.Y > Config.Story.pockets.y - 100 or hero.scene ~= nil"),
			"a commuter lets go in any scene"
		)
		local CS = src(SV .. "ContractService.luau")
		local a = string.find(CS, "for _, r in runs[player] or {} do\n\t\t\tteardown(r)", 1, true)
		local b = string.find(CS, "runs[player] = list\n\t\t-- build once", 1, true)
		check(a ~= nil and b ~= nil and a < b, "a reload tears the old character's contract sites down first")
		check(
			has(SV .. "EventService.luau", "not ev.target.Parent and e ~= nil and e.health >= e.maxHealth"),
			"double"
		)
	end)

	test(
		"Polish pass 15 #14 #15: a flight cut by a defeat says so; a task force start says who was left",
		function()
			local BS = SV .. "BeaconService.luau"
			check(has(BS, 'Net.fire("FastTravelDone", player, trip.beacon)'), "the device drops the flight")
			check(has(BS, "task.defer(trip.after, false)"), "travelTo's caller hears it never landed")
			check(
				has(SV .. "TaskForceService.luau", "if run and MissionService.runOf(p) ~= run then"),
				"a squad member left out is told"
			)
		end
	)

	---------------------------------------------------------------------------
	-- The device
	---------------------------------------------------------------------------

	test(
		"Polish pass 15 #17 #20: no casting under a mission beat; a run's stage lines end at home",
		function()
			check(
				has(
					"src/client/Controllers/CombatClient.luau",
					'if scene and scene.owner == "mission" and scene.beat and not scene.free then'
				),
				"CombatClient.fire waits out the beat"
			)
			local GC = src("src/client/Controllers/GuideClient.luau")
			check(
				string.find(GC, 'if inRun then\n\t\t\tGuideHud.cancel("stage")', 1, true) ~= nil,
				"cancel at home"
			)
			check(string.find(GC, "inRun = true", 1, true) ~= nil, "after any run packet")
		end
	)
end
