-- The thirtieth polish pass (2026-11-26): the endgame and the long-term loops (levels 30 to 50, Legacy, gear at the top
-- end, Lumen Dust, the Legendary and Mythic hunt, the daily and weekly loops, the Hero Pass's pace, the long goals and
-- the pacing sim). No new feature, no save change. #0 is the late-game timeline: EconomySim's full model (the spec's
-- play model plus the daily login and quests, the weekly episode and Heroic from level 40) for 400 heroes over 220
-- hours, the median hours to each level from 30 to the cap and what opens there.
-- The list is notes/Polish Pass.md ("Thirtieth pass"); the Studio checks are notes/Tasks.md 2950-2999. Called from
-- tests/run.luau:
--   require("./polish_pass30_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 30" runs just these (LATE_REPORT=1 prints the timeline, the loot and the pass tables).

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local Rng = require("../src/shared/Rng")
	local Progress = require("../src/shared/Progress")
	local EconomySim = require("../src/shared/EconomySim")
	local LongGoals = require("../src/shared/LongGoals")
	local ProfileSchema = require("../src/shared/ProfileSchema")
	local HqRules = require("../src/shared/HqRules")
	local LootTable = require("../src/shared/LootTable")
	local GearMath = require("../src/shared/GearMath")
	local PassRules = require("../src/shared/PassRules")
	local DailyRules = require("../src/shared/DailyRules")
	local report = process.env.LATE_REPORT == "1"
	local CAP = Config.Stats.levelCap
	local G = Config.Gear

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
	local SV = "src/server/Services/"

	---------------------------------------------------------------------------
	-- #0 the late-game timeline
	---------------------------------------------------------------------------
	test("Polish pass 30 #0: the late-game timeline (levels 30 to 50, the full model)", function()
		local r = EconomySim.run(Config, 400, 220, 2026, { full = true })
		local spec = EconomySim.run(Config, 400, 220, 2026)
		if report then
			print("  level  hours (full)  +h    hours (spec)  opens there")
			for L = 30, CAP do
				print(
					string.format(
						"  %5d  %8.1f  %5.1f  %10.1f    %s",
						L,
						r.hoursTo[L],
						r.hoursTo[L] - r.hoursTo[L - 1],
						spec.hoursTo[L],
						Progress.unlockAt(Config, L) or "-"
					)
				)
			end
		end
		for L = 31, CAP do
			check(r.hoursTo[L] > r.hoursTo[L - 1], string.format("level %d comes after %d", L, L - 1))
			check(r.hoursTo[L] <= spec.hoursTo[L], string.format("the full model is never slower at %d", L))
		end
		check(r.hoursTo[CAP] < math.huge, "most heroes reach the cap in 220 hours of the full model")
		-- the band 40 to the cap is the long goal: about two to five hours a level, never a wall
		for L = 41, CAP do
			local h = r.hoursTo[L] - r.hoursTo[L - 1]
			check(h >= 1.5 and h <= 6, string.format("level %d takes %.1f h", L, h))
		end
		-- the longest run of levels from 30 to the cap with nothing named on the level-up line
		local run, worst = 0, 0
		for L = 31, CAP do
			if Progress.unlockAt(Config, L) then
				run = 0
			else
				run += 1
				worst = math.max(worst, run)
			end
		end
		check(worst <= 5, "no more than 5 levels in a row with nothing new from 30 (" .. worst .. ")")
		-- a Legacy run (every mission cleared, +10%) still gets back to the cap
		local leg = EconomySim.run(Config, 200, 260, 2026, { full = true, legacy = 1 })
		if report then
			print(
				string.format(
					"  Legacy run 1: level 15 at %.1f h, 30 at %.1f, 40 at %.1f, the cap at %.1f (first run %.1f, %.1f, %.1f, %.1f)",
					leg.hoursTo[15],
					leg.hoursTo[30],
					leg.hoursTo[40],
					leg.hoursTo[CAP],
					r.hoursTo[15],
					r.hoursTo[30],
					r.hoursTo[40],
					r.hoursTo[CAP]
				)
			)
		end
		check(leg.hoursTo[CAP] < math.huge, "a Legacy run reaches the cap")
	end)

	---------------------------------------------------------------------------
	-- #1 the Legacy goal
	---------------------------------------------------------------------------
	test("Polish pass 30 #1: the Legacy goal ends at the last rank that gives anything", function()
		local p = ProfileSchema.default()
		local view = ProfileSchema.clientView(p)
		view.level = CAP
		local max = Config.Hq.legacy.maxRanks
		check(
			math.abs(max * Config.Economy.bonus.legacyEach - Config.Economy.bonus.legacyMax) < 1e-9,
			"the bonus stops at the same rank"
		)
		local row = LongGoals.rows(Config, view, nil)[1]
		check(row.id == "legacy" and row.need == max, "Legacy of " .. max .. " (was 10): " .. row.need)
		check(#row.note > 0 and #row.note <= 70, "a short note: " .. row.note)
		view.legacy = max
		local done = LongGoals.rows(Config, view, nil)[1]
		check(done.have == done.need and done.note ~= row.note, "full at the last rank: " .. done.note)
		check(has("src/shared/LongGoals.luau", "Config.Hq.legacy.maxRanks"), "from Config.Hq.legacy")
	end)

	---------------------------------------------------------------------------
	-- #2 #3 what a Legacy keeps
	---------------------------------------------------------------------------
	test("Polish pass 30 #2 #3: a Legacy keeps mobility training and the job", function()
		local profile = ProfileSchema.default()
		local c = profile.characters[1]
		c.level = CAP
		c.mobRanks = { 5, 3, 0, 1, 0 }
		c.mobMoves = { 1, 2, 0, 0, 0, 0, 0, 0, 0, 0 }
		c.jobs.pick = "Scout"
		c.jobs.xp.Scout = 2600
		c.ranks.ChainLightning = 4
		check(HqRules.retire(Config, profile, 1, 1000) ~= nil, "retired")
		local n = profile.characters[1]
		check(n.level == 1 and n.legacy == 1, "a new run")
		check(n.mobRanks[1] == 5 and n.mobRanks[2] == 3 and n.mobRanks[4] == 1, "mobility ranks kept")
		check(n.mobMoves[1] == 1 and n.mobMoves[2] == 2, "the choice moves kept")
		check(n.jobs.pick == "Scout" and n.jobs.xp.Scout == 2600, "the job and its progress kept")
		check((n.ranks.ChainLightning or 0) <= 1, "skill ranks still start over")
	end)

	---------------------------------------------------------------------------
	-- #4 #5 the Legendary roll for every defeated boss
	---------------------------------------------------------------------------
	-- a typical level 45 hero's boss fights (Config.Economy.sim.bossTiers: joined, contributor, MVP)
	local function hunt(level: number, fights: number, seed: number): (number, number)
		local rng = Rng.new(seed)
		local pity = { epic = 0, legendary = 0, mythic = 0 }
		local leg, myth = 0, 0
		local T3 = Config.Economy.sim.bossTiers
		for _ = 1, fights do
			local x = rng:next()
			local tier = if x < T3[1] then "participant" elseif x < T3[1] + T3[2] then "contributor" else "mvp"
			local srcs = if tier == "participant"
				then { "bossParticipant" }
				elseif tier == "contributor" then { "bossContributor" }
				else { "bossContributor", "bossMvp" }
			for _, s in srcs do
				for _, t in LootTable.roll(Config, rng, s, { level = level, pity = pity }) do
					if t == "Legendary" then
						leg += 1
					end
				end
			end
			if LootTable.mythic(Config, rng, tier, { level = level, pity = pity }) then
				myth += 1
			end
			if LootTable.legendary(Config, rng, tier, { level = level, pity = pity }) then
				leg += 1
			end
		end
		return leg, myth
	end

	test("Polish pass 30 #4 #5: every defeated boss rolls a Legendary, sharing the MVP's pity", function()
		local LG = Config.Loot.legendary
		check(
			LG and LG.chance.participant > 0 and LG.chance.contributor > LG.chance.participant,
			"the chances"
		)
		check(LG.chance.mvp == nil, "the MVPs keep their own roll (bossMvp)")
		local gate = G.tierLevel.Legendary
		local high = {
			next = function()
				return 0.99
			end,
			int = function(_, a)
				return a
			end,
		}
		local pity = { epic = 0, legendary = 0 }
		check(
			not LootTable.legendary(Config, high, "participant", { level = gate - 1, pity = pity }),
			"gated"
		)
		check(pity.legendary == 0, "below the gate the pity stands")
		for _ = 1, Config.Loot.pity.legendary - 1 do
			check(
				not LootTable.legendary(Config, high, "participant", { level = gate, pity = pity }),
				"a miss"
			)
		end
		check(
			LootTable.legendary(Config, high, "contributor", { level = gate, pity = pity }),
			"the pity's piece"
		)
		check(pity.legendary == 0, "and it starts over")
		-- shared: misses on the new roll bring the MVP's pity closer
		pity.legendary = Config.Loot.pity.legendary - 1
		local out = LootTable.roll(Config, high, "bossMvp", { level = gate, pity = pity })
		check(out[1] == "Legendary", "an MVP roll right after 14 missed rolls is the pity's Legendary")
		check(
			not LootTable.legendary(Config, high, "floor", { level = 50, pity = pity }),
			"the floor rolls none"
		)
		-- the hunt at level 45: hours a Legendary and a Mythic at 1.2 bosses an hour (Config.Economy.sim.per30.boss)
		local fights, n = 150, 160
		local L, M = 0, 0
		for i = 1, n do
			local l, m = hunt(45, fights, 900 + i)
			L += l
			M += m
		end
		local perHour = Config.Economy.sim.per30.boss * 2
		local hLeg = fights * n / L / perHour
		local hMyth = fights * n / M / perHour
		if report then
			print(string.format("  level 45: a Legendary every %.1f h, a Mythic every %.1f h", hLeg, hMyth))
		end
		check(hLeg < hMyth, string.format("Legendary (%.1f h) before Mythic (%.1f h)", hLeg, hMyth))
		check(hLeg >= 6 and hLeg <= 16, string.format("a Legendary about every 10 hours (%.1f)", hLeg))
		check(hMyth >= 15 and hMyth <= 35, string.format("a Mythic about every 25 hours (%.1f)", hMyth))
		local info = LootTable.infoRows(Config)
		local pityRow = info[#info - 1][2]
		check(
			string.find(pityRow, "participant 2%", 1, true) ~= nil,
			"Loot Info shows the new roll: " .. pityRow
		)
		check(
			has(
				SV .. "BossService.luau",
				'tier ~= "mvp" and GearService.grantLegendary(player, tier, f.level)'
			),
			"wired"
		)
		check(
			has(SV .. "GearService.luau", "LootTable.legendary(Config, rng, bossTier"),
			"GearService rolls it"
		)
	end)

	---------------------------------------------------------------------------
	-- #6 the hero's own set
	---------------------------------------------------------------------------
	test("Polish pass 30 #6: Epic set pieces lean to the hero's own path's set", function()
		local share = Config.Loot.ownSet
		check(share > 0 and share < 1, "a share, not all of them")
		local rng = Rng.new(30)
		local own, n = 0, 4000
		local volt = table.find(G.setOrder, "Stormcaller")
		for _ = 1, n do
			local p = GearMath.roll(Config, rng, "Epic", 45, { slot = "head", path = "Volt" })
			if p.set == volt then
				own += 1
			end
		end
		local want = share + (1 - share) / #G.setOrder
		check(math.abs(own / n - want) < 0.03, string.format("Stormcaller %.2f (want %.2f)", own / n, want))
		-- a path with no set rolls as before, and so does a roll with no path
		local a, b = Rng.new(5), Rng.new(5)
		local p1 = GearMath.roll(Config, a, "Epic", 45, { slot = "hands", path = "Fire" })
		local p2 = GearMath.roll(Config, b, "Epic", 45, { slot = "hands" })
		check(p1.set == p2.set and p1.main == p2.main, "no set for Fire: the same roll as no path")
		check(has(SV .. "GearService.luau", "path = hero.startSet"), "drops pass the hero's path")
	end)

	---------------------------------------------------------------------------
	-- #7 salvage gives back upgrade Dust
	---------------------------------------------------------------------------
	test("Polish pass 30 #7: salvaging an upgraded piece gives back part of its upgrade Dust", function()
		local rng = Rng.new(7)
		local leg = GearMath.roll(Config, rng, "Legendary", 40, { slot = "chest" })
		local base = GearMath.salvageValue(Config, leg)
		check(base == 160, "an un-upgraded Legendary is as before (160)")
		local spent = 0
		for _ = 1, 10 do
			spent += GearMath.upgradeCost(Config, leg) :: number
			leg.up += 1
		end
		check(GearMath.upgradeSpent(Config, leg) == spent, "the Dust a +10 took: " .. spent)
		local back = GearMath.salvageValue(Config, leg) - base
		local share = G.salvage.upgradeBack
		check(math.abs(back - spent * share) <= 1, string.format("%d of %d back", back, spent))
		check(back < spent, "never more than went in (no Dust loop)")
		check(GearMath.salvageValue(Config, leg) > 1000, "a +10 Legendary is no longer 160 Dust")
	end)

	---------------------------------------------------------------------------
	-- #8 a Mythic in a slot you lack
	---------------------------------------------------------------------------
	test("Polish pass 30 #8: a Mythic drops in a slot the account has no Mythic in", function()
		local rng = Rng.new(8)
		local stash = {}
		local seen = {}
		for i = 1, 7 do
			local slot = GearMath.mythicSlot(Config, rng, stash)
			check(not seen[slot], "Mythic " .. i .. " in a new slot: " .. slot)
			seen[slot] = true
			local p = GearMath.roll(Config, rng, "Mythic", 45, { slot = slot })
			check(
				GearMath.isMythic(Config, p) and GearMath.slotName(Config, p) == slot,
				"the piece is that slot's"
			)
			table.insert(stash, p)
		end
		check(GearMath.mythicSlot(Config, rng, stash) ~= "gadget", "then any stat slot again")
		-- the expected Mythics for a full set: 7 now, about 18 at random (7 x H7)
		local h7 = 0
		for k = 1, 7 do
			h7 += 7 / k
		end
		if report then
			print(string.format("  a full Mythic set: 7 Mythics (was about %.1f at random)", h7))
		end
		check(has(SV .. "GearService.luau", "GearMath.mythicSlot(Config, rng, profile.stash)"), "wired")
	end)

	---------------------------------------------------------------------------
	-- #9 a boss's Legendary and Mythic at the hero's level
	---------------------------------------------------------------------------
	test("Polish pass 30 #9: a boss's Legendary and Mythic pieces come at the hero's own level", function()
		check(GearMath.pieceZone(Config, "Mythic", true, 15, 45) == 45, "a level 45 hero on a level 15 boss")
		check(GearMath.pieceZone(Config, "Legendary", true, 15, 45) == 45, "the Legendary too")
		check(GearMath.pieceZone(Config, "Epic", true, 15, 45) == 15, "an Epic follows the boss")
		check(
			GearMath.pieceZone(Config, "Legendary", false, 15, 45) == 15,
			"a non-boss drop follows the zone"
		)
		check(GearMath.pieceZone(Config, "Mythic", true, 50, 42) == 50, "never lower than the boss")
		check(
			select(2, string.gsub(src(SV .. "GearService.luau"), "GearMath.pieceZone%(", "")) >= 3,
			"grant, grantMythic and grantLegendary"
		)
	end)

	---------------------------------------------------------------------------
	-- #10 #11 the Hero Pass: nothing lost at a season's end, a season-long pace
	---------------------------------------------------------------------------
	test("Polish pass 30 #10: a season's end claims every tier reached and left unclaimed", function()
		local P = Config.Pass
		local profile = ProfileSchema.default()
		PassRules.roll(profile.pass, 1)
		profile.pass.xp = 12 * P.xpPerTier + 10
		check(PassRules.claim(Config, profile, 2, false), "tier 2 claimed by hand")
		local rows = PassRules.settle(Config, profile, 1)
		check(#rows == 0, "nothing while the season runs")
		rows = PassRules.settle(Config, profile, 2)
		check(#rows == 11, "the 11 other free tiers reached: " .. #rows)
		local credits = 0
		for _, row in rows do
			if row.kind == "credits" then
				credits += row.v
			end
		end
		check(credits > 0, "their Credits come back to pay")
		check(ProfileSchema.Bits.get(profile.pass.titles, 1), "tier 2's title stays (it was claimed)")
		check(#PassRules.settle(Config, profile, 2) == 0, "settled once")
		-- a buyer's paid tiers too
		local buyer = ProfileSchema.default()
		PassRules.roll(buyer.pass, 1)
		buyer.pass.paid = true
		buyer.pass.xp = 4 * P.xpPerTier
		local got = PassRules.settle(Config, buyer, 2)
		local paid = 0
		for t = 1, 4 do
			if PassRules.reward(P, 1, t, true) then
				paid += 1
			end
		end
		check(#got == 4 + paid, "free and paid tiers 1 to 4: " .. #got)
		check(PassRules.roll(buyer.pass, 2) and buyer.pass.xp == 0, "then the new season starts")
		check(
			has(SV .. "PassService.luau", "PassRules.settle(Config, profile, season)"),
			"the server settles"
		)
		check(has(SV .. "PassService.luau", "EconomyService.addCredits(player, credits)"), "and pays")
	end)

	-- Days to the free track's last tier for a player of `hours` a day: Pass XP from the play model's incidents,
	-- contracts and bosses (Config.Economy.sim.per30), the daily first win and the weekly episode (4 steps and done)
	local function passDays(hours: number): number
		local P, E, S = Config.Pass, Config.Episodes, Config.Economy.sim.per30
		local perHour = 2 * (S.incident * P.xp.incident + S.contract * P.xp.contract + S.boss * P.xp.boss)
		local week = 4 * E.stepXp + E.doneXp
		local need = P.tiers * P.xpPerTier
		local xp, day = 0, 0
		while xp < need and day < 500 do
			day += 1
			xp += perHour * hours + P.xp.dailyFirst
			if (day - 1) % 7 == 0 then
				xp += week
			end
		end
		return day
	end

	test("Polish pass 30 #11: the Hero Pass free track lasts the season for a daily player", function()
		local season = Config.Pass.weeks * 7
		local d2, d1, dh = passDays(2), passDays(1), passDays(0.5)
		if report then
			print(
				string.format(
					"  free track's tier %d: 2 h a day day %d, 1 h day %d, 30 min day %d (season %d days)",
					Config.Pass.tiers,
					d2,
					d1,
					dh,
					season
				)
			)
		end
		check(d2 >= 3 * 7, "the 2 h player is still earning in week 4 (" .. d2 .. ")")
		check(d1 >= 4 * 7 and d1 <= season, "an hour a day finishes in weeks 5 to 8 (" .. d1 .. ")")
		check(dh <= season, "half an hour a day still finishes (" .. dh .. ")")
	end)

	---------------------------------------------------------------------------
	-- #12 daily quests a hero can do
	---------------------------------------------------------------------------
	test("Polish pass 30 #12: a daily quest the hero cannot count is passed over", function()
		local D = Config.Daily
		local hit = false
		for day = 20000, 20200 do
			local all = DailyRules.picks(Config, day, CAP)
			local some = false
			for _, id in all do
				if DailyRules.quest(Config, id).key == "sideQuest" then
					some = true
				end
			end
			if some then
				hit = true
				local picks = DailyRules.picks(Config, day, CAP, { sideQuest = true })
				check(#picks == D.picks, "still " .. D.picks .. " quests on day " .. day)
				for _, id in picks do
					check(
						DailyRules.quest(Config, id).key ~= "sideQuest",
						"no side quest step on day " .. day
					)
				end
			end
		end
		check(hit, "some days roll the side quest step")
		local d = ProfileSchema.default().daily
		check(DailyRules.roll(Config, d, 20001, CAP, { sideQuest = true }), "roll takes the keys")
		check(
			has(SV .. "DailyService.luau", "if today > d.qday then cannot(profile, lvl) else nil"),
			"worked out once a new day rolls"
		)
		check(
			has(SV .. "DailyService.luau", "SideQuestPlan.canReplay(Config, chain)"),
			"a replayable chain counts"
		)
	end)

	---------------------------------------------------------------------------
	-- #13 the 40 to 50 band has a goal halfway
	---------------------------------------------------------------------------
	test("Polish pass 30 #13: move training's last rank is the goal between 40 and the cap", function()
		local R = Config.Move.ranks.levels
		local last = R[#R]
		check(last > G.tierLevel.Mythic and last < CAP, "between Mythic (40) and the cap: " .. last)
		check(string.find(Progress.unlockAt(Config, last) or "", "Move training", 1, true) ~= nil, "named")
		check(select(1, Progress.nextUnlock(Config, 40)) == last, "the next unlock after 40")
		for i = 2, #R do
			check(R[i] > R[i - 1], "ranks in order")
		end
	end)

	---------------------------------------------------------------------------
	-- #14 the full model and the Legacy run in the pacing sim
	---------------------------------------------------------------------------
	test("Polish pass 30 #14: the pacing sim's full model and Legacy runs", function()
		local spec = EconomySim.run(Config, 200, 10, 2026)
		local again = EconomySim.run(Config, 200, 10, 2026, {})
		check(spec.median == again.median and spec.p90 == again.p90, "no options: the spec's model as before")
		local full = EconomySim.run(Config, 200, 10, 2026, { full = true })
		check(full.median >= spec.median, "the full model earns at least as much")
		local leg = EconomySim.run(Config, 100, 10, 2026, { legacy = 1 })
		check(leg.hoursTo[1] == 0 and leg.median >= 1, "a Legacy run starts at level 1")
		check(
			has("src/shared/EconomySim.luau", "r * Progress.rookie(Config, h.level)"),
			"the rookie boost kept"
		)
		check(
			Config.Economy.sim.full.dailyShare > 0 and Config.Economy.sim.full.episodeShare > 0,
			"the knobs"
		)
	end)
end
