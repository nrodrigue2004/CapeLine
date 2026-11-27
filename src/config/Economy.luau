-- Economy and levels (spec: Economy and monetization; Creator, HQ, levels and Legacy > Levels). One soft
-- currency (Credits), one progression track (Renown), one crafting material (Lumen Dust). No trading.
-- All numbers are tuning guesses (Balance.Economy in the spec).
return {
	-- xpToNext(L) = round(100 x 1.12^(L - 1)) up to level 40 (cumulative about 68,400 before `mid` below); from 40 to
	-- the cap (Stats.levelCap) each step is lateGrowth x the one before, so the endgame band keeps about the same
	-- hours a level as the late 30s instead of 12% more each (40 to 50 is about 87,600 more Renown; EconomySim)
	-- mid: (nate's card 2026-11-26, "Slow levels 10 to 15 a bit": "levels 10 to 15 take about 1.5x longer, so level
	-- 15 lands near 50 minutes") the steps from level `from` up to `to` + 1 take `mult` x the curve's Renown. Missions'
	-- and the boss's lump pay make time grow slower than Renown, so x2.2 is what makes 10 to 15 take about 1.3x to 2x
	-- as long: level 15 at 43 to 50 minutes after the prologue (tests/first30_sim.luau; was 26 to 35), the first 30
	-- minutes unchanged (levels 1 to 40 now about 70,500 Renown). NATE TO TUNE
	levels = {
		base = 100,
		growth = 1.12,
		lateFrom = 40,
		lateGrowth = 1.03,
		mid = { from = 10, to = 14, mult = 2.2 },
	},
	-- Earn formulas (L = zone level): value = base + perLevel x L
	earn = {
		incident = { credits = { 20, 1.5 }, renown = { 25, 2 } },
		rescue = { credits = { 10, 0.5 }, renown = { 15, 1 } },
		contract = { credits = { 80, 4 }, renown = { 60, 5 } }, -- contract Credits come from the contract table (M6)
		mission = { credits = { 100, 8 }, renown = { 200, 10 } },
		bossParticipant = { credits = { 150, 0 }, renown = { 400, 15 } },
		bossContributor = { credits = { 250, 0 }, renown = { 600, 20 } },
		bossMvp = { credits = { 400, 0 }, renown = { 900, 25 } },
		deepCache = { credits = { 60, 4 }, renown = { 20, 1 } }, -- a sunken cargo cache (Config.Deep)
		deepRescue = { credits = { 30, 1.5 }, renown = { 45, 3 } }, -- a commuter swum out of the Sunken Line
	},
	-- Bonuses multiply, then round; the whole stack is capped at x4
	bonus = {
		friendEach = 0.10,
		friendMax = 0.30,
		firstContracts = 5, -- the first 5 contracts per day pay x2
		firstContractMult = 2,
		legacyEach = 0.10,
		legacyMax = 0.50,
		factionEach = 0.02,
		factionMax = 0.10,
		doublePass = 2, -- the 2x pass: earned Credits and Renown only (M9)
		cap = 4,
	},
	-- Balance knobs over the earn formulas above (M9 economy sim): every Credit and Renown reward is
	-- multiplied by these, contracts and bosses included
	scale = { credits = 1.4, renown = 0.35 },
	-- The rookie boost (list-combat 2026-11-20): Renown x renown[level] at hero levels 1 to 6, then 1, so
	-- a new hero reaches level 5 and a new power in about 15 minutes (Progress.rookie, EconomyService.addRenown;
	-- EconomySim.firstSession checks it with the onboarding timeline)
	-- (polish pass 25) gap: a reward paid more than this many levels above the hero (a world boss, a city event: the
	-- server's median level) is not boosted (Progress.rookie's payLevel). NATE TO TUNE.
	rookie = { renown = { 3, 3, 3.3, 1.5, 1.2, 1.1 }, gap = 4 },
	-- The 1,000-hero sim's play model (EconomySim): what a typical hero does in 30 minutes (a model to
	-- check the numbers against, not a rule), a 2 hour session per day, skill factor, friends, 2x pass share
	sim = {
		per30 = { incident = 6, rescue = 4, contract = 1.5, boss = 0.6 },
		bossTiers = { 0.6, 0.3, 0.1 }, -- joined, contributor, MVP
		contractKinds = { "DroneSweep", "RescueRun", "ShardRecovery", "Escort" },
		skill = { 0.7, 1.3 },
		friends = { 0, 2 },
		passShare = 0.04,
		sessionHours = 2,
		reserve = 1.25, -- keeps this much of a price in hand before buying HQ levels or styles
		stylePrice = 1200, -- a mid Gizmo style
		missionMinutes = 6, -- a story mission's length in the first-session model (EconomySim.firstSession)
		-- (polish pass 30) the full model (EconomySim.run's opts.full; the late-game timeline in tests/polish_pass30_test):
		-- the income the spec's model leaves out. Each play day (one session) the login streak's reward and the three
		-- daily quests and their bonus at the hero's level (Config.Daily; `dailyShare` of days all three are done);
		-- each 7 days the weekly episode's four steps (Config.Episodes, `episodeShare` of weeks); from Heroic.minLevel
		-- the Heroic incidents and contracts (Config.Heroic chance and takeShare, x rewardMult). A model, not a rule.
		full = { dailyShare = 0.8, episodeShare = 0.6 },
	},
	-- Sinks
	hqLevels = { 2000, 5000, 12000, 25000, 50000 }, -- HQ levels 2 to 6 (M9)
	start = { credits = 0, banked = 0, dust = 0 },
}
