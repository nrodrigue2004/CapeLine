-- The thirty-first polish pass (2026-11-26): a correctness review of passes 23 to 30 and nate's three cards, for what
-- only Studio runs (server services, remotes, the device). No new feature, no save change, no tuning number changed.
-- Each fix has a focused check here: pure rules run in Lune; where only the service can run, the source is read.
-- The list is notes/Polish Pass.md ("Thirty-first pass"); the Studio checks are notes/Tasks.md 3000-3049. Called from
-- tests/run.luau:
--   require("./polish_pass31_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 31" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local AbilityRules = require("../src/shared/AbilityRules")
	local IncidentPlan = require("../src/shared/IncidentPlan")
	local PvpRules = require("../src/shared/PvpRules")
	local SendGate = require("../src/shared/SendGate")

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

	---------------------------------------------------------------------------
	-- #1 a slot fill away from a safehouse only in the loadout in use (pass 25's fillsOnly swapped loadouts)
	---------------------------------------------------------------------------
	test("Polish pass 31 #1: filling an empty slot anywhere never swaps to the other loadout", function()
		-- the hole: loadout 2 with an empty slot "filled" in the street passed fillsOnly, and setLoadout then put
		-- loadout 2 in hand (loadoutIndex = index)
		local two = { set = "Volt", skills = { "a", "b" } }
		local filled = { set = "Volt", skills = { "a", "b", "c" } }
		check(
			AbilityRules.fillsOnly(two, filled),
			"a fill of loadout 2 on its own is a fill (pass 25's rule)"
		)
		local A = SV .. "AbilityService.luau"
		check(
			has(
				A,
				"local fills = index == hero.loadoutIndex\n\t\tand AbilityRules.fillsOnly(hero.loadouts[index] or hero.loadout, loadout)"
			),
			"setLoadout lets a fill through only for the loadout in hand"
		)
		check(has(A, "if not here and not fills then"), "anything else still needs canSwap's place")
		check(
			has(A, "hero.loadoutIndex = index"),
			"(saving a loadout still puts it in hand: why the gate is needed)"
		)
	end)

	---------------------------------------------------------------------------
	-- #2 an evil twin's travel ring stays through its flight (pass 27's live check faded it at the launch)
	---------------------------------------------------------------------------
	test("Polish pass 31 #2: a twin's travel warning stays up through the wind-up and the flight", function()
		local ES = src("src/shared/EnemySim.luau")
		-- the cause: the warn lasts wind + air, the windup flag only the wind (the launch zeroes it)
		check(string.find(ES, "t = row.wind + row.air", 1, true) ~= nil, "the travel warn is wind + air long")
		check(
			string.find(ES, 'tv.phase = "air"\n\t\t\ttv.t0 = now\n\t\t\te.windupUntil = 0', 1, true) ~= nil,
			"the launch drops the windup flag"
		)
		local CC = "src/client/Controllers/CombatClient.luau"
		check(has(CC, "or (travelUntil[e] or 0) > now"), "windingUp also holds while the twin's travel runs")
		check(
			has(CC, "then os.clock() + (ev[11] or 0.6) + 0.35")
				and has(CC, "elseif ev[9] == 2 then os.clock() + (ev[11] or 1) + 0.15"),
			"TRAVEL stage 1 holds to the launch, stage 2 through the flight"
		)
		check(has(CC, "else nil\n\t\t\tif ev[9] == 1 then"), "the landing (stage 3) ends it")
		check(has(CC, "ev[9], windingUp(ev[2]))"), "the WARN marker still takes the live check (pass 27)")
		-- a twin's travel numbers fit the holds: the wind's slack covers the server's 0.25 s launch grace
		for _, m in Config.Enemies.EvilTwin.twin.mobility do
			local tr = m.travel
			if tr then
				check(
					tr.wind > 0 and tr.air > 0,
					"travel " .. tostring(tr.kind) .. " has a wind and a flight"
				)
			end
		end
	end)

	---------------------------------------------------------------------------
	-- #3 a held incident clock reaches the device (pass 25: the device counted a clock the server held)
	---------------------------------------------------------------------------
	test("Polish pass 31 #3: an incident's held clock is sent while it waits", function()
		local IC = Config.Incidents
		local inc: any = { started = 0, deadline = 75, done = false, failed = false }
		local gate = SendGate.new(Config.Net.stateKeep)
		local sent = 0
		for t = 0, 4, 0.5 do
			IncidentPlan.holdClock(IC, inc, t, false, t)
			local row = { 1, 0, 1, 0, 1, math.floor(inc.deadline - t), 1, 0 }
			if SendGate.due(gate, "p", SendGate.rowKey(row, 6), t) then
				sent += 1
			end
			check(math.floor(inc.deadline - t) == 75, "held: the full 75 s at " .. t)
		end
		-- the cause: nothing in the row changes while held, so the keep-alive gate sends it once in 5 s while the
		-- device counts it down
		check(sent == 1, "the gate alone sends a held row once a keep-alive (" .. sent .. ")")
		local IS = SV .. "IncidentService.luau"
		check(has(IS, "local held = not inc.ended and not inc.plan.clocked"), "a held row is marked")
		check(
			has(IS, "if held or SendGate.due(gate, player, SendGate.rowKey(row, 6), now) then"),
			"and goes every send (Incidents.spawner.updateRate) until the clock runs"
		)
	end)

	---------------------------------------------------------------------------
	-- #4 the PvP ledger's paid-defeat book is pruned (pass 24's lossOk kept every loser for good)
	---------------------------------------------------------------------------
	test("Polish pass 31 #4: the PvP loss book forgets a loser's hour once it is over", function()
		local ledger = PvpRules.newLedger()
		check(PvpRules.lossOk(Config, ledger, 7, 100), "a first defeat pays")
		check(PvpRules.lossOk(Config, ledger, 8, 200), "another hero's too")
		local ctx = { winnerLevel = 20, loserLevel = 20, sameSide = false, inBoss = false }
		PvpRules.win(Config, ledger, 1, 2, 2000, ctx)
		check(ledger.losses ~= nil and ledger.losses[7] ~= nil, "inside the hour the defeats are kept")
		PvpRules.win(Config, ledger, 1, 2, 100 + 3601, ctx)
		check(ledger.losses ~= nil and ledger.losses[7] == nil, "hero 7's hour is over: forgotten")
		check(ledger.losses ~= nil and ledger.losses[8] ~= nil, "hero 8's still runs")
		-- the cap still holds inside the hour
		local L2 = PvpRules.newLedger()
		local cap = Config.Pvp.loss.perHour
		for i = 1, cap do
			check(PvpRules.lossOk(Config, L2, 9, i), "defeat " .. i .. " pays")
		end
		check(not PvpRules.lossOk(Config, L2, 9, cap + 1), "past perHour it does not")
		PvpRules.win(Config, L2, 1, 2, cap + 10, ctx)
		check(not PvpRules.lossOk(Config, L2, 9, cap + 20), "pruning never forgets a running hour")
	end)

	---------------------------------------------------------------------------
	-- #5 the spawn protection badge while the hold keeps it full (pass 24's protectStep moved it with no packet)
	---------------------------------------------------------------------------
	test(
		"Polish pass 31 #5: the device's protection badge lasts while the safe-area hold keeps it",
		function()
			local P = Config.Pvp
			local f: any = PvpRules.newFlag()
			PvpRules.protect(Config, f, 0)
			for t = 1, 20 do
				PvpRules.protectStep(Config, f, true, t)
			end
			-- the cause: the server's protection is still full 20 s in, while the spawn packet said spawnProtect s
			check(f.protectUntil == 20 + P.spawnProtect, "the hold keeps it full in the safe area")
			check(20 > P.spawnProtect, "(longer than the badge the spawn packet carried)")
			PvpRules.protectStep(Config, f, false, 21)
			check(
				f.protectHold == nil and f.protectUntil == 20 + P.spawnProtect,
				"stepping out starts the real count"
			)
			local FS = SV .. "FlagService.luau"
			check(
				has(
					FS,
					"shownProtect = math.max(protect, f.protectHold + (P.protectHoldMax or 0) - now + P.spawnProtect)"
				),
				"while held the badge reads the most the hold can last"
			)
			check(has(FS, 'if f.protectHold then "h" else "",'), "the hold's end changes the packet key")
			check(has(FS, "protectLeft = shownProtect,"), "FlagState carries it")
		end
	)
end
