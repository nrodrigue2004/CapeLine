-- Gale Warning, the free event chain (missions lane 2026-11-23, Everything Left 873; nate's pick "Earn it in a later
-- free event"): after Hero Pass season 2 (Riptide) ends, any hero who does not own the Gale path plays a story
-- chain at BHN 24 Studios whose finale gives the path; owners and repeat players play it for Credits only.
-- ONLY="Gale event" runs these. Called from tests/run.luau.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local SideQuestPlan = require("../src/shared/SideQuestPlan")
	local PassRules = require("../src/shared/PassRules")
	local ProfileSchema = require("../src/shared/ProfileSchema")
	local AbilityRules = require("../src/shared/AbilityRules")
	local QuestJuice = require("../src/shared/QuestJuice")
	local CinemaPlan = require("../src/shared/CinemaPlan")
	local RoguesFile = require("../src/shared/RoguesFile")
	local VillainCards = require("../src/shared/VillainCards")
	local SQ = Config.SideQuests
	local P = Config.Pass

	local chain = SideQuestPlan.chain(Config, "GaleWarning") :: any

	-- os.time() inside a season (1-based) and week
	local function at(season: number, week: number?): number
		local w = P.startWeek + (season - 1) * P.weeks + ((week or 1) - 1)
		return (w * 7 - 3) * 86400 + 3600
	end

	local function hero(): any
		local c = ProfileSchema.newCharacter("hero")
		c.story = c.story or {}
		c.story.pinned = 0
		return c
	end

	local function withEarly(on: boolean, fn: () -> ())
		local was = SQ.events.early
		SQ.events.early = on
		local ok, err = pcall(fn)
		SQ.events.early = was
		if not ok then
			error(err)
		end
	end

	-- the live clock is before season 3 today; these pure checks pass a time, and the state ones flip `early`
	test("Gale event: the chain is a real, valid, story-driven event chain with variety and co-op", function()
		check(chain ~= nil, "Gale Warning exists")
		if not chain then
			return
		end
		local bad = SideQuestPlan.checkChain(Config, chain, { [chain.id] = chain })
		check(#bad == 0, "valid: " .. table.concat(bad, "; "))
		local all = SideQuestPlan.validate(Config)
		check(#all == 0, "all side quest data valid: " .. table.concat(all, "; "))
		check(chain.layer == "event" and table.find(SQ.layers, "event") ~= nil, "the event layer")
		check(
			chain.event.path == "Gale" and Config.Abilities.passPaths.Gale == 2,
			"Gale, season 2's pass path"
		)
		check(chain.replay == true, "replayable")
		check(#chain.steps >= 4 and #chain.steps <= 6, "4 to 6 steps (" .. #chain.steps .. ")")
		local kinds = {}
		for _, st in chain.steps do
			for _, side in { "hero", "villain" } do
				local g = SideQuestPlan.goal(st, side)
				check(g ~= nil, "each step has a " .. side .. " goal")
				if g then
					kinds[g.kind] = (kinds[g.kind] or 0) + 1
				end
			end
		end
		check(
			kinds.fight ~= nil and kinds.chase ~= nil and kinds.carry ~= nil,
			"a fight, a chase and a rescue"
		)
		check(kinds.finale == 2, "the mini-boss finale for both sides")
		local storm = SideQuestPlan.goal(chain.steps[2], "hero") :: any
		check(storm.kind == "fight" and storm.weather == "windy", "the fight runs in a wind storm")
		check(
			Config.Weather.kinds.windy ~= nil and Config.Weather.kinds.windy.gust > 0,
			"windy is a gusty weather"
		)
		local chase = SideQuestPlan.goal(chain.steps[3], "hero") :: any
		check(chase.kind == "chase" and chase.hops >= 4, "a rooftop chase")
		local fin = SideQuestPlan.goal(chain.steps[#chain.steps], "hero") :: any
		check(table.find(SQ.finale.enemies, fin.enemy) ~= nil and fin.hpMult >= 2, "a boss-lite robot")
		check(Config.Enemies[fin.enemy].fake == nil, "a machine, not a person")
		-- co-op: shared steps are one goal for a squad (with each side's own line)
		local shared = 0
		for _, st in chain.steps do
			if SideQuestPlan.shared(st) then
				shared += 1
				check(st.hero.villainText ~= nil, "a shared step has a villain line")
			end
		end
		check(shared >= 4, "most steps are shared by a mixed squad (" .. shared .. ")")
		local g = SideQuestPlan.newGroup(chain.id, 2)
		local _, fresh = SideQuestPlan.join(g, chain.steps[2], 1, "hero")
		local _, fresh2 = SideQuestPlan.join(g, chain.steps[2], 2, "villain")
		check(fresh and not fresh2, "a hero and a villain share the squall fight")
		-- the cinematic beats: an opening scene, one before the finale and the closing scene
		check(chain.steps[1].scene == "galeStill", "the opening scene")
		check(chain.steps[#chain.steps].scene == "squallRises", "Squall steps up before the finale")
		check(chain.doneScene == "galeGift", "the closing scene once he falls")
		for _, id in { "galeStill", "squallRises", "galeGift" } do
			local sc = Config.Cinema.scenes[id]
			check(sc ~= nil and sc.client == true, id .. ": a device scene")
			check(sc and CinemaPlan.check(Config, sc), id .. ": 5 to 20 s, shots back to back")
			check(sc and CinemaPlan.namedBit(Config, sc.bit), id .. ": a named scene bit")
			for _, l in (sc and sc.lines) or {} do
				check(
					Config.Story.guides.speakers[l.who] ~= nil or SQ.givers[l.who] ~= nil,
					id .. ": speaker " .. tostring(l.who)
				)
			end
		end
		local bits = {}
		for id, sc in Config.Cinema.scenes do
			if type(sc) == "table" and sc.bit then
				check(bits[sc.bit] == nil, "scene bit " .. sc.bit .. " once (" .. id .. ")")
				bits[sc.bit] = true
			end
		end
		-- the giver, the villain's card and page, the title
		local gv = SQ.givers.WeatherDesk
		check(
			gv and gv.event == true and gv.relay == true and gv.site == "Studio",
			"Winnie's weather desk relay"
		)
		check(Config.Story.guides.speakers.squall ~= nil, "Captain Squall speaks")
		check(Config.Story.unlocks.titles.Windborne == 35, "the Windborne title")
		check(#RoguesFile.forChain(Config, chain.id) == 1, "Captain Squall's Rogues File page")
		local vp = VillainCards.problems(Config)
		check(#vp == 0, "villain cards: " .. table.concat(vp, "; "))
		check(table.find(VillainCards.names(Config), "CAPTAIN SQUALL") ~= nil, "his name card")
	end)

	test(
		"Gale event: opens only once season 2 has ended, by the Hero Pass schedule; a switch opens it early",
		function()
			check(PassRules.season(P, at(2, 8)) == 2 and PassRules.season(P, at(3, 1)) == 3, "the test clock")
			withEarly(false, function()
				check(not SideQuestPlan.eventOpen(Config, chain, at(1, 4)), "closed in season 1")
				check(not SideQuestPlan.eventOpen(Config, chain, at(2, 8)), "closed in season 2's last week")
				check(SideQuestPlan.eventOpen(Config, chain, at(3, 1)), "open from season 3's first week")
				check(SideQuestPlan.eventOpen(Config, chain, at(5, 3)), "and later on (it stays)")
				check(not SideQuestPlan.giverOpen(Config, "WeatherDesk", at(2, 1)), "no giver in season 2")
				check(SideQuestPlan.giverOpen(Config, "WeatherDesk", at(3, 2)), "Winnie in season 3")
				check(SideQuestPlan.giverOpen(Config, "Nora", at(1, 1)), "every other giver always")
				-- an end season closes it again
				local closing = table.clone(chain)
				closing.event = { path = "Gale", lastSeason = 3 }
				check(SideQuestPlan.eventOpen(Config, closing, at(3, 8)), "open through its last season")
				check(not SideQuestPlan.eventOpen(Config, closing, at(4, 1)), "closed after it")
				-- the state: locked by season (hidden) before, open after
				local c = hero()
				local st, why, n = SideQuestPlan.state(Config, c, chain, 30, "hero", at(2, 4))
				check(st == "locked" and why == "season" and n == 2, "locked until season 2 ends")
				st = SideQuestPlan.state(Config, c, chain, 30, "hero", at(3, 1))
				check(st == "open", "open for any hero after")
				st, why = SideQuestPlan.state(Config, c, chain, 30, "villain", at(3, 1))
				check(st == "open", "for villains too")
				st, why = SideQuestPlan.state(Config, c, chain, 2, "hero", at(3, 1))
				check(st == "locked" and why == "level", "from level 5")
			end)
			-- the live clock today is before season 3: the Journal hides it, the giver has nothing, unless the switch
			local live = PassRules.season(P, os.time())
			if live <= 2 then
				withEarly(false, function()
					local c = hero()
					for _, r in SideQuestPlan.journal(Config, c, 30, "hero", false, {}) do
						check(r.bit ~= chain.bit, "hidden from the Journal before it opens")
					end
					local pick, kind = SideQuestPlan.talkPick(Config, c, "WeatherDesk", 30, "hero", false)
					check(pick == nil and kind == "none", "Winnie has nothing yet")
					check(
						SideQuestPlan.giverWhy(Config, c, "WeatherDesk", 30, "hero", false) == nil,
						"and no lock hint"
					)
					check(not SideQuestPlan.accept(Config, c, chain, 30, "hero", true), "cannot be taken")
				end)
			end
			withEarly(true, function()
				check(SideQuestPlan.eventOpen(Config, chain, at(1, 1)), "the switch opens it now")
				local c = hero()
				local found = false
				for _, r in SideQuestPlan.journal(Config, c, 30, "hero", false, {}) do
					found = found or (r.bit == chain.bit and r.state == "open" and r.replay == nil)
				end
				check(found, "the Journal lists it open, not a replay")
			end)
			check(SQ.events.early == false, "ships on the schedule (the switch is off)")
		end
	)

	test("Gale event: the finale gives Gale once; owners and repeat runs play for Credits only", function()
		withEarly(true, function()
			local profile = ProfileSchema.default()
			local c = hero()
			profile.characters = { c }
			check(
				not SideQuestPlan.isReplay(Config, chain, c, profile),
				"a first run for someone without Gale"
			)
			local ok = SideQuestPlan.accept(Config, c, chain, 30, "hero", false)
			check(
				ok and SideQuestPlan.stepOf(c, chain) == 1 and c.story.pinned == chain.bit,
				"taken and tracked"
			)
			for _ = 1, #chain.steps - 1 do
				check(SideQuestPlan.advance(c, chain) == "next", "a step")
			end
			check(not SideQuestPlan.isReplay(Config, chain, c, profile), "still a first run at the finale")
			check(SideQuestPlan.advance(c, chain) == "done", "the finale")
			check(SideQuestPlan.eventPrize(Config, chain, profile) == "Gale", "Gale is given")
			check(PassRules.ownedPaths(Config, profile).Gale == true, "on the account (profile.pass.paths)")
			check(
				AbilityRules.pathOwned(Config, "Gale", PassRules.ownedPaths(Config, profile)),
				"the pass gate is open: Gale may be picked and borrowed"
			)
			check(SideQuestPlan.eventPrize(Config, chain, profile) == nil, "never twice")
			-- a replay: offered again, Credits only
			check(SideQuestPlan.isReplay(Config, chain, c, profile), "a second run is a replay")
			local pick, kind = SideQuestPlan.talkPick(Config, c, "WeatherDesk", 30, "hero", false)
			check(pick == chain and kind == "replay", "Winnie offers it again")
			local row
			for _, r in
				SideQuestPlan.journal(Config, c, 30, "hero", false, PassRules.ownedPaths(Config, profile))
			do
				if r.bit == chain.bit then
					row = r
				end
			end
			check(row and row.state == "done" and row.replay == true, "the Journal shows REPLAY")
			check(SideQuestPlan.accept(Config, c, chain, 30, "hero", true), "taken again")
			check(
				SideQuestPlan.stepOf(c, chain) == 1 and SideQuestPlan.isDone(c, chain),
				"from step 1, still done"
			)
			-- a hero whose account owns Gale from the season 2 pass tier: a replay from the start
			local owner = ProfileSchema.default()
			PassRules.give(Config, owner, { kind = "path", v = "Gale" })
			local c2 = hero()
			owner.characters = { c2 }
			check(SideQuestPlan.isReplay(Config, chain, c2, owner), "a pass owner plays a replay")
			check(SideQuestPlan.eventPrize(Config, chain, owner) == nil, "and never gets the path again")
			for _, r in
				SideQuestPlan.journal(Config, c2, 30, "hero", false, PassRules.ownedPaths(Config, owner))
			do
				if r.bit == chain.bit then
					check(r.state == "open" and r.replay == true, "open, marked Credits only")
				end
			end
			-- the result cards
			local first = QuestJuice.result(Config, chain, 900, 40, { path = "Gale" })
			check(table.find(first.rewards, "NEW POWER PATH: GALE") ~= nil, "the card names the path")
			check(table.find(first.rewards, "NEW TITLE: WINDBORNE") ~= nil, "and the title")
			local again = QuestJuice.result(Config, chain, 900, 0, { replay = true })
			check(
				#again.rewards == 1 and again.rewards[1] == "REPLAY: CREDITS ONLY",
				"a replay's card: Credits only"
			)
			-- the Odd Jobs badge and HQ trophy never wait on an event chain
			local c3 = hero()
			local sq = SideQuestPlan.save(c3)
			for _, ch in SQ.chains do
				local u = ch.unlock or {}
				if
					not ch.dev
					and not ch.event
					and (not u.side or u.side == "hero")
					and (not u.origin or u.origin == c3.origin)
				then
					ProfileSchema.Bits.set(sq.done, ch.bit, true)
				end
			end
			check(SideQuestPlan.allDone(Config, c3), "every side quest done without the event")
		end)
	end)

	test("Gale event: the server pays it, the device shows it, no save change", function()
		local svc = fs.readFile("src/server/Services/SideQuestService.luau")
		local a =
			string.find(svc, "local replay = SideQuestPlan.isReplay(Config, chain, c, profile)", 1, true)
		local b = string.find(svc, "local res = SideQuestPlan.advance(c, chain)", 1, true)
		check(a ~= nil and b ~= nil and a < b, "the replay is worked out before the step moves on")
		check(
			string.find(svc, "SideQuestPlan.eventPrize(Config, chain, profile)", 1, true) ~= nil,
			"the prize"
		)
		check(
			string.find(svc, "hero.paths = PassRules.ownedPaths(Config, profile)", 1, true) ~= nil,
			"opened live"
		)
		check(string.find(svc, 'kind == "offer" or kind == "replay"', 1, true) ~= nil, "a Talk replays")
		check(
			string.find(svc, "SideQuestPlan.giverOpen(Config, id)", 1, true) ~= nil,
			"Winnie only while open"
		)
		check(
			string.find(svc, "SideQuestService.placeEventGivers()", 1, true) ~= nil,
			"and steps out mid-server"
		)
		local story = fs.readFile("src/server/Services/StoryService.luau")
		check(
			string.find(story, "PassRules.ownedPaths(Config, DataService.get(player))", 1, true) ~= nil,
			"rows"
		)
		local dev = fs.readFile("src/server/Services/DevService.luau")
		check(string.find(dev, "eventchains = function", 1, true) ~= nil, "the Studio switch")
		local wfx = fs.readFile("src/client/Fx/WeatherFx.luau")
		check(
			string.find(wfx, "local held = questWeather()", 1, true) ~= nil,
			"the squall's wind on the device"
		)
		local hud = fs.readFile("src/client/Ui/StoryHud.luau")
		check(
			string.find(hud, "CinemaClient.playScene(chain.doneScene)", 1, true) ~= nil,
			"the closing scene"
		)
		local jr = fs.readFile("src/client/Ui/Journal.luau")
		check(string.find(jr, 'actButton(f, "REPLAY", 1', 1, true) ~= nil, "the Journal's REPLAY")
		check(ProfileSchema.VERSION == 23, "no save bump: progress in sq, the prize in pass.paths")
		-- nothing sold: the chain's reward is a pay share and a title, the path never on a paid track or shop
		for k in chain.reward do
			check(k == "share" or k == "title", "reward " .. k)
		end
		for s, season in P.seasons do
			for _, r in season.paid or {} do
				check(
					not (type(r) == "table" and r.kind == "path"),
					"season " .. s .. "'s paid track has no path"
				)
			end
		end
		local text = fs.readFile("src/config/SideQuests.luau")
		check(
			string.find(text, "PLACEHOLDER ART: no dress or portrait of its own yet", 1, true) ~= nil,
			"flagged"
		)
	end)
end
