-- The Scout and HQ Operator jobs (Everything Left 492, 2026-11-23; Config.Jobs, Shared.JobRules, JobService, Ui.JobHud).
-- ONLY="Jobs" runs these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local JobRules = require("../src/shared/JobRules")
	local ProfileSchema = require("../src/shared/ProfileSchema")
	local BadgeRules = require("../src/shared/BadgeRules")
	local J = Config.Jobs

	test("Jobs: ranks climb, perks open by rank, only the picked job earns", function()
		check(#J.ranks == 10, "ranks 1 to 10")
		for i = 2, #J.ranks do
			check(J.ranks[i] > J.ranks[i - 1], "each rank needs more")
		end
		local jobs = JobRules.default(Config)
		check(jobs.pick == "", "no job at first")
		check(JobRules.earn(Config, jobs, "Scout", "beacon") == nil, "no job, no progress")
		check(JobRules.pick(Config, jobs, "Scout"), "take the Scout job")
		check(not JobRules.pick(Config, jobs, "Nope"), "no such job")
		local amount = JobRules.earn(Config, jobs, "Scout", "beacon")
		check(amount == J.jobs.Scout.earn.beacon, "a beacon pays")
		check(JobRules.earn(Config, jobs, "Operator", "haul") == nil, "the other job does not earn")
		jobs.xp.Scout = J.ranks[3]
		check(JobRules.rank(Config, jobs.xp.Scout) == 3, "rank 3")
		check(JobRules.mine(Config, jobs, "Scout", "sweep") == true, "the sweep opens at 3")
		check(JobRules.mine(Config, jobs, "Scout", "radar") == 1.25, "radar at 2")
		jobs.xp.Scout = J.ranks[7]
		check(JobRules.mine(Config, jobs, "Scout", "radar") == 1.5, "the higher radar perk wins")
		check(JobRules.mine(Config, jobs, "Operator", "slots") == nil, "not the picked job: no perk")
		-- switching keeps progress
		JobRules.pick(Config, jobs, "Operator")
		check(jobs.xp.Scout == J.ranks[7], "the Scout's progress is kept")
		local _, before, after = JobRules.earn(Config, jobs, "Operator", "haul", 5)
		check(after >= before, "rank never drops")
	end)

	test("Jobs: no perk is a combat stat, titles at ranks 5 and 10", function()
		local banned =
			{ damage = true, health = true, defence = true, defense = true, power = true, crit = true }
		for id, def in J.jobs do
			local titles = 0
			for _, p in def.perks do
				for k in p do
					check(not banned[k], id .. ": no combat stat perks")
				end
				if p.title then
					titles += 1
					check(def.titles[p.title] ~= nil, id .. ": the title has a name")
				end
				check(type(p.text) == "string" and #p.text > 0, id .. ": every perk says what it does")
			end
			check(titles == 2, id .. ": two titles")
		end
		local jobs = JobRules.default(Config)
		check(#JobRules.titles(Config, jobs) == 0, "none at rank 1")
		jobs.xp.Scout = J.ranks[10]
		local t = JobRules.titles(Config, jobs)
		check(#t == 2 and t[1].name == "Trailblazer" and t[2].name == "Pathfinder", "both Scout titles at 10")
		check(t[1].id > J.titleBase and t[2].id < J.titleBase + 1000, "ids in the jobs' own range")
		-- the title list shows them
		local profile = ProfileSchema.default()
		local c = ProfileSchema.active(profile)
		c.jobs.xp.Operator = J.ranks[5]
		local found = false
		for _, row in BadgeRules.titles(Config, profile, c) do
			found = found or row.name == "Dispatcher"
		end
		check(found, "the title list holds the job title")
	end)

	test("Jobs: the ops desk sends, runs and pays", function()
		local jobs = JobRules.default(Config)
		jobs.seed = 4242
		local now = 1800000000
		local offers = JobRules.offers(Config, jobs, now)
		check(#offers == J.ops.offers, "the desk's size")
		local seen = {}
		for _, o in offers do
			check(not seen[o], "no repeats")
			seen[o] = true
		end
		local again = JobRules.offers(Config, jobs, now + 60)
		check(table.concat(offers, ",") == table.concat(again, ","), "the same desk all window")
		local slot, why = JobRules.dispatch(Config, jobs, offers[1], now)
		check(slot == nil and why == "job", "only the HQ Operator sends ops")
		JobRules.pick(Config, jobs, "Operator")
		slot = JobRules.dispatch(Config, jobs, offers[1], now)
		check(slot == 1, "into the first slot")
		local _, why2 = JobRules.dispatch(Config, jobs, offers[2], now)
		check(why2 == "busy", "one slot at rank 1")
		local cr, _, _, n = JobRules.collect(Config, jobs, now + 10)
		check(n == 0 and cr == 0, "nothing before it ends")
		local op = J.ops.list[offers[1]]
		local credits, dust, minutes, done = JobRules.collect(Config, jobs, now + op.minutes * 60)
		check(
			done == 1 and credits == op.credits and dust == op.dust and minutes == op.minutes,
			"pays when done"
		)
		check(jobs.ops[1] == false, "the slot is free again")
		jobs.xp.Operator = J.ranks[7]
		check(JobRules.slots(Config, jobs) == 3, "three slots at 7")
		check(#JobRules.offers(Config, jobs, now) == 4, "a bigger desk at 2")
		check(JobRules.opSeconds(Config, jobs, offers[1]) < op.minutes * 60, "faster at 6")
		-- a hard check on pay: an hour of ops never beats a level 6 HQ's drones by much (NATE TO TUNE)
		for _, o in J.ops.list do
			check(o.credits / o.minutes <= 4, o.name .. ": under 4 Credits a minute")
		end
	end)

	test("Jobs: the save keeps and repairs a hero's jobs", function()
		local profile = ProfileSchema.default()
		local c = ProfileSchema.active(profile)
		check(type(c.jobs) == "table" and c.jobs.pick == "", "a new hero has the jobs table")
		c.jobs.pick = "Scout"
		c.jobs.xp.Scout = 777
		c.jobs.ops[2] = { o = 3, e = 123, w = 4 }
		local loaded = ProfileSchema.load(ProfileSchema.deepCopy(profile))
		local lc = ProfileSchema.active(loaded)
		check(lc.jobs.pick == "Scout" and lc.jobs.xp.Scout == 777, "kept")
		check(type(lc.jobs.ops[2]) == "table" and lc.jobs.ops[2].o == 3, "a running op is kept")
		local bad = ProfileSchema.deepCopy(profile)
		local bc = ProfileSchema.active(bad)
		bc.jobs = { pick = "Wizard", xp = { Scout = -5, Junk = 9 }, ops = { "x", { o = 999, e = 1, w = 1 } } }
		local fixed = ProfileSchema.active(ProfileSchema.load(bad))
		check(fixed.jobs.pick == "", "an unknown job is dropped")
		check(fixed.jobs.xp.Scout == 0 and fixed.jobs.xp.Junk == nil, "bad progress repaired")
		check(fixed.jobs.ops[1] == false and fixed.jobs.ops[2] == false, "bad slots freed")
		local old = ProfileSchema.deepCopy(profile)
		ProfileSchema.active(old).jobs = nil
		check(ProfileSchema.active(ProfileSchema.load(old)).jobs.pick == "", "an older save gets the table")
	end)

	test("Jobs: wired from the server to the Journal", function()
		local svc = fs.readFile("src/server/Services/JobService.luau")
		for _, s in
			{
				"BeaconService.Discovered",
				"UnderwaterService.CacheOpened",
				"LoreService.Found",
				"HqService.Collected",
				"DeathService.Pinged",
				"EnemyService.Killed",
			}
		do
			check(string.find(svc, s, 1, true) ~= nil, "JobService listens to " .. s)
		end
		check(
			string.find(fs.readFile("src/server/init.server.luau"), 'boot("JobService"', 1, true) ~= nil,
			"booted"
		)
		check(
			string.find(fs.readFile("src/client/Ui/Journal.luau"), "JobHud.drawInto", 1, true) ~= nil,
			"the JOBS tab"
		)
		check(
			string.find(fs.readFile("src/client/Ui/Radar.luau"), "JobClient.radarScale", 1, true) ~= nil,
			"radar perk"
		)
		for _, r in { "JobOpen", "JobPick", "JobDispatch", "JobCollect", "JobState", "JobEarned", "JobMarks" } do
			check(
				string.find(fs.readFile("src/shared/Remotes.luau"), r .. " = {", 1, true) ~= nil,
				r .. " remote"
			)
		end
	end)

	test("Jobs: save v23 gives an old save's heroes an empty jobs table", function()
		local ProfileSchema = require("../src/shared/ProfileSchema")
		check(ProfileSchema.VERSION >= 23 and ProfileSchema.MIGRATIONS[23] ~= nil, "v23 migration")
		local old = { characters = { {}, { jobs = "junk" } } }
		ProfileSchema.MIGRATIONS[23](old)
		check(type(old.characters[1].jobs) == "table" and type(old.characters[2].jobs) == "table", "filled")
	end)
	test(
		"Jobs: the Bounty Hunter earns from bounties, wins and control points, and sees bounties on the radar",
		function()
			local JobRules = require("../src/shared/JobRules")
			local fs = require("@lune/fs")
			local H = Config.Jobs.jobs.Hunter
			check(H ~= nil and table.find(Config.Jobs.order, "Hunter") ~= nil, "the Hunter is a job")
			check(H.earn.bounty > H.earn.capture and H.earn.capture > H.earn.win, "a bounty pays most")
			local jobs = JobRules.default(Config)
			check(JobRules.pick(Config, jobs, "Hunter"), "it can be picked")
			check(JobRules.mine(Config, jobs, "Hunter", "bountyMarks") == nil, "rank 1 has no perks")
			jobs.xp.Hunter = Config.Jobs.ranks[7]
			check(JobRules.mine(Config, jobs, "Hunter", "bountyPay") == 1.25, "rank 7 pays 25% more")
			check(JobRules.mine(Config, jobs, "Hunter", "trackTop") == true, "rank 6 tracks the top bounty")
			jobs.pick = "Scout"
			check(JobRules.mine(Config, jobs, "Hunter", "bountyPay") == nil, "only while it is your job")
			local old = { pick = "Scout", xp = { Scout = 50, Operator = 0 }, ops = {}, seed = 3 }
			local fixed = JobRules.repair(Config, old)
			check(fixed.xp.Hunter == 0 and fixed.xp.Scout == 50, "an old save gains the Hunter at 0")
			local svc = fs.readFile("src/server/Services/JobService.luau")
			for _, s in
				{
					"DeathService.BountyCollected",
					"DeathService.PvpWon",
					"ControlService.Captured",
					"DeathService.bountyBonus = ",
				}
			do
				check(string.find(svc, s, 1, true) ~= nil, "JobService: " .. s)
			end
			local ds = fs.readFile("src/server/Services/DeathService.luau")
			check(
				string.find(ds, "DeathService.bountyBonus(winner.player)", 1, true) ~= nil,
				"the bounty pay takes the perk"
			)
			check(
				string.find(fs.readFile("src/client/Ui/Radar.luau"), 'perk("Hunter", "trackTop")', 1, true)
					~= nil,
				"the radar draws it"
			)
		end
	)
end
