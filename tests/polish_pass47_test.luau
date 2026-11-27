-- The forty-seventh polish pass (2026-11-27): a runtime correctness review of what passes 31 to 45 added or changed, for
-- what only Studio or a live server would hit (Roblox API semantics, players leaving, Downed heroes, long servers). No
-- new feature, no save change (ProfileSchema untouched). Lune never runs a service, a device or CollectionService, so
-- most checks read the source; the boss rotation is replayed on the real BossMath with the service's own rule. The
-- list is notes/Polish Pass.md ("Forty-seventh pass"); the Studio checks are notes/Tasks.md 4300-4349. Called from
-- tests/run.luau:
--   require("./polish_pass47_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 47" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local BossMath = require("../src/shared/BossMath")
	local GearMath = require("../src/shared/GearMath")
	local PvpRules = require("../src/shared/PvpRules")
	local SV = "src/server/Services/"
	local CL = "src/client/Controllers/"

	local cache: { [string]: string } = {}
	local function src(path: string): string
		if not cache[path] then
			cache[path] = fs.readFile(path)
		end
		return cache[path]
	end
	local function has(path: string, text: string): boolean
		return string.find(src(path), text, 1, true) ~= nil
	end

	test("Polish pass 47 #1: every rescue prompt already on the device takes the hero's own reach", function()
		local G = CL .. "GadgetClient.luau"
		local body = src(G)
		local init = string.find(body, "function GadgetClient.init()", 1, true)
		local loop = string.find(
			body,
			'for _, prompt in CollectionService:GetTagged("RescuePrompt") do',
			init or 1,
			true
		)
		local signal =
			string.find(body, 'GetInstanceAddedSignal("RescuePrompt"):Connect(rescuePrompt)', 1, true)
		local palm = string.find(body, "local hadPalm = false", 1, true)
		check(init ~= nil and loop ~= nil and signal ~= nil and palm ~= nil, "the init's pieces")
		check(
			loop ~= nil and palm ~= nil and loop < palm,
			"the prompts here at start are set before the perk watch"
		)
		-- the server's copy reaches as far as the perk; a hero without it is held to 12 + 4 on the server
		local IC = Config.Incidents
		local server = GearMath.rescueReach(Config, { MagnetPalm = true }, IC.rescueRange, 0)
		local plain = GearMath.rescueReach(Config, {}, IC.rescueRange, 0)
		check(
			server > plain + 4,
			"a prompt left at the server's reach shows past the server's check for a plain hero"
		)
		check(
			has(SV .. "SiteKit.luau", "> GearMath.rescueReach(Config, hero.perks, IC.rescueRange, 0) + 4"),
			"kept"
		)
	end)

	test("Polish pass 47 #2: a promised near boss skips a far boss's turn once, never every fight", function()
		local B = Config.Boss
		local function far(id: string): boolean
			return id == "LumenMaw" or id == "LeviathanEngine" or id == "QuarryTitan"
		end
		local function dist(id: string): number
			return if far(id) then 2000 else 100
		end
		check(BossMath.firstNear(Config, 1, dist, 1) == nil, "a turn already skipped is not skipped again")
		check(BossMath.firstNear(Config, 1, dist, 0) ~= nil, "another turn still is")
		-- BossService's rule (begin and promise), with an account still at 0 bosses joined on the server all along:
		-- every fight's end promises again
		local function run(useSkip: boolean, fights: number): { [string]: number }
			local turn, override, skipped = 0, nil, nil
			local seen: { [string]: number } = {}
			for _ = 1, fights do
				if not override then
					override = BossMath.firstNear(Config, turn, dist, if useSkip then skipped else nil)
				end
				local id = override or BossMath.nextInOrder(Config, turn)
				if override then
					override = nil
					skipped = turn
				else
					turn += 1
				end
				seen[id] = (seen[id] or 0) + 1
			end
			return seen
		end
		local before, after = run(false, 28), run(true, 28)
		local farBefore, farAfter = 0, 0
		for _, id in B.order do
			if far(id) then
				farBefore += before[id] or 0
				farAfter += after[id] or 0
				check((after[id] or 0) >= 2, id .. " still comes (" .. tostring(after[id] or 0) .. " in 28)")
			end
		end
		check(farBefore == 0, "before: the far bosses never came (" .. farBefore .. ")")
		check(farAfter >= 6, "after: " .. farAfter .. " far bosses in 28 fights")
		local BS = SV .. "BossService.luau"
		check(has(BS, "local skippedTurn: number? = nil"), "the service keeps the skipped turn")
		check(has(BS, "skippedTurn = turn"), "begin notes it")
		check(has(BS, "end, skippedTurn)"), "promise passes it")
		check(has(BS, "firstOverride = nil -- (polish pass 45)"), "pass 45's kept turn")
	end)

	test(
		"Polish pass 47 #3: a Downed swimmer keeps its commuter but opens, picks up and delivers nothing",
		function()
			local U = SV .. "UnderwaterService.luau"
			local body = src(U)
			local a = string.find(body, "local pos = if hero.player", 1, true)
			local b = a and string.find(body, "then HeroService.position(hero)", a, true)
			local cond = if a and b then string.sub(body, a, b) else ""
			check(
				string.find(cond, "and not hero.downed", 1, true) ~= nil,
				"no position (no action) while Downed"
			)
			check(string.find(cond, "and not hero.traveling", 1, true) ~= nil, "nor on a trip")
			-- and with no position it still keeps hold while Downed (pass 38), lets go when defeated or on a trip
			check(PvpRules.holdsCarry(true, true, false), "Downed: keeps hold")
			check(not PvpRules.holdsCarry(false, false, false), "defeated: lets go")
			check(not PvpRules.holdsCarry(true, true, true), "a trip: lets go")
			check(has(U, "if carriers[hero.id] and not holds then"), "the hold check stands")
			check(has(SV .. "SiteKit.luau", "and hero.downed"), "SiteKit's citizens wait the same way")
		end
	)

	-- (2026-11-27, nate: "i loaded the game and this is all i see, unplayable": an empty sky, the HUD, no hero, no
	-- error box) a server start step that yields and never returns held every later step (no profile, no hero), and a
	-- failed LoadCharacter was swallowed; the loading card left at 12 s whatever the server was doing
	test(
		"Polish pass 47 #9: a stuck start step or a failed hero load shows on screen and blocks nothing",
		function()
			local boot = src("src/server/init.server.luau")
			check(
				string.find(boot, "local thread = task.spawn(function()", 1, true) ~= nil,
				"each step on its own thread"
			)
			check(
				string.find(boot, "debug.traceback(thread)", 1, true) ~= nil,
				"a stuck step shows the line it waits on"
			)
			check(string.find(boot, 'SetAttribute("BootStep", name)', 1, true) ~= nil, "the step running now")
			check(string.find(boot, 'SetAttribute("BootStep", "ready")', 1, true) ~= nil, "ready when done")
			check(
				string.find(boot, "task.spawn(pcall, player.LoadCharacter", 1, true) == nil,
				"no silent hero load"
			)
			check(
				string.find(boot, "hero failed to load (try %d)", 1, true) ~= nil,
				"a failed hero load is reported"
			)
			local ls = src("src/first/LoadingScreen.client.luau")
			check(string.find(ls, "or booting()", 1, true) ~= nil, "the card waits while the server starts")
			check(string.find(ls, '"STARTING THE CITY: "', 1, true) ~= nil, "and names the step")
			local eb = src("src/client/Controllers/ErrorBox.luau")
			check(string.find(eb, "No hero 25 s after joining", 1, true) ~= nil, "no hero says so")
			check(
				string.find(eb, "Hero not loaded 25 s after joining", 1, true) ~= nil,
				"a body with no hero says so"
			)
		end
	)
end
