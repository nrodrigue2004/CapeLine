-- PvP, death and anti-abuse (spec: PvP, death and anti-abuse rules; Fame and Infamy; Anti-exploit checks).
-- PvE is the default. The flag is server-owned; every rule here is read by PvpRules and the M8 services.
-- (tune)
return {
	minLevel = 10, -- the flag button appears and the Crater can force PvP from this level

	flag = {
		setEvery = 5, -- the client can ask at most once per 5 s
		offAfter = 60, -- turning off needs 60 s with no PvP damage dealt or taken
		combat = 15, -- "in PvP combat" for support and combat logging: PvP damage this recent
		-- (polish pass 24) a hero who dealt PvP damage this recently is not covered by a safehouse's radius (PvP still
		-- both ways there): stepping out to hit and back in to hide behind the safe ring (the Crater's combatHold, for
		-- the safehouses). HQ, pockets, scenes and travel stay safe at once. NATE TO TUNE
		safeHold = 10,
	},

	-- Safe areas: HQ and safehouses (radius 40, SafehouseService) and mission pockets
	spawnProtect = 5, -- seconds after a respawn; ended early by attacking, never reused
	-- (polish pass 24) the 5 s count only from when the respawned hero first steps out of the safe area it came back
	-- in (it ran out inside the safehouse's radius, where nobody could hit it anyway); at most this long held there
	protectHoldMax = 60,

	crater = {
		id = "CometCrater", -- the landmark (Config.World.landmarks)
		warn = 5, -- seconds of warning ring at the border before PvP is forced
		leaveOut = 24, -- Leave places the hero this far outside the border
		combatHold = 10, -- seconds PvP stays on outside the ring after PvP damage dealt or taken (no hit and hide)
		outGrace = 1.5, -- seconds outside before a hero counts as out (no flicker on the border; polish pass)
		renownMult = 1.5, -- +50% Renown while inside
		-- (polish pass 24, nate's "could someone cheese it if they keep running in and out of it?") a hero who walks
		-- back in within `rewarn` s of leaving gets what was left of the warning, not a fresh 5 s, so stepping in and
		-- out never keeps a hero in the unhittable warning; a control point's ring the same. NATE TO TUNE
		rewarn = 30,
	},

	-- Stat compression: effective = baseline x (1 + bonus x clamp(total / baseline - 1, 0, 1)).
	-- Power and Health have a level baseline. Focus, Precision and Resolve have none (their baseline is 0),
	-- so their gear value counts at minorScale in PvP instead (Decisions.md, 2026-11-16).
	compressBonus = 0.10,
	-- (polish pass 24) levels: in a PvP hit the lower hero's Power and Health baselines read a level lifted to within
	-- `levelBand` of the higher (PvpRules.levels); the higher keeps its own level, ranks and mods. Before it a 10-level
	-- gap was a 2.5x to 3x time-to-kill edge, 30 levels about 9x (tests/polish_pass24_test.luau #0). 5 > 3 on nate's card
	-- 2026-11-26 ("Tighter"). NATE TO TUNE
	levelBand = 3,
	-- (nate's card 2026-11-26, "Close the PvP gap further": "Tighter: ranks count less", with levelBand 5 > 3) in a
	-- PvP hit the lower hero's skill and super ranks read at least the rank a hero of the HIGHER hero's level typically
	-- has: { level, rank } steps, the balance sim's typical build. Edge after: about 1.3x to 1.4x at any gap while both
	-- have a super, 1.7x to 1.9x when the lower hero is under the super's level 20. Only the hit's damage is lifted
	-- (rank 2's coeff, the mod and the capstone, mod pick 1 when it has none); cooldowns, slots, the super's unlock and
	-- weapon Mastery stay its own (weapon skills' ranks lift like a power's).
	-- tests/polish_pass24_test.luau #0c. NATE TO TUNE
	rankLift = {
		skill = { { 15, 2 }, { 25, 3 }, { 40, 5 } },
		super = { { 40, 2 } },
	},
	minorScale = 0.25,
	superMult = 0.6, -- supers deal 60% to players
	-- (polish pass 24) every PvP hit x `scale` at the fight's level (the higher hero's; { level, scale }, straight
	-- between), then at most `hitCap` of the target's health in one hit. After passes 13 and 14 two heroes of a level
	-- beat each other in 1.6 to 2.7 s of an opener (a super one-shot a level 30 or 40 hero); with these a fight between
	-- two typical heroes of a level takes about 12 s (nate's card 2026-11-26: "About 12 seconds"; tests/polish_pass24_test.luau #0). NATE TO TUNE
	damage = {
		scale = { { 10, 0.285 }, { 15, 0.24 }, { 30, 0.158 }, { 40, 0.125 }, { 50, 0.117 } },
		hitCap = 0.4,
	},
	setMult = 0.5, -- Epic set damage bonuses count half (they follow the Legendary perk table)

	-- Stuns and roots: each repeat within 8 s is halved, then 3 s immune (Status, pvp = true)
	-- (polish pass 24) families: the holds that stop a hero acting share one count (a stun, a float and a knockup
	-- chained one after another, each fresh, held a hero 4 to 6 s); a root (moving only) keeps its own
	dr = {
		window = 8,
		immune = 3,
		families = {
			stun = "control",
			float = "control",
			knockup = "control",
			toy = "control",
			root = "root",
		},
	},

	knock = { maxDistance = 30, upSpeed = 40, scale = 0.5 }, -- knockback, pull and knockup on players (an impulse); scale: the PvP share of a move's knockback (Combat.knock)

	-- Defeat and death
	downed = {
		time = 10, -- PvE: Downed this long, then Defeated
		reviveTime = 3, -- an ally holds this long next to the Downed hero
		reviveWarden = 1.5, -- Warden Controllers (the Controller class) revive faster
		reviveRange = 8,
		reviveHealth = 0.35, -- back up with this share of health
		-- (polish pass 2026-11-23) robot and boss hits miss a just-revived hero for this many seconds, so the robots
		-- that downed them never drop them again before they can stand and move (PvP hits are not covered)
		reviveGrace = 2.5,
		reviveRenown = 40, -- the helper's Renown pop
		giveUp = 2, -- Give Up respawns this long after the tap
		crawlSpeed = 4, -- studs a second while Downed
		pingLife = 8, -- a Help marker shows this long on allies' screens
		pingRange = 600, -- allies this close see the Help marker
		-- (polish pass 38) with nobody who could revive within `helpRange` studs (a player hero standing, not travelling,
		-- who may support this one: same phase, PvP's support rule), the count runs out `soloTime` s after the last
		-- such helper was near (from the Down when there never was one): a solo hero waited the whole 10 s for help that
		-- could not come (pass 36: in a pocket too). A helper coming back in range gives the full count back; a revive in
		-- progress always holds it (PvpRules.downEnds). NATE TO TUNE
		soloTime = 4,
		helpRange = 150,
		-- (polish pass 38) robot and boss hits miss a hero this long after a respawn lands them (a robot pack by the
		-- safehouse pad shot a new body as it stood); like the revive grace, ended by the hero's first cast or throw
		-- (PvpRules.graceOn). NATE TO TUNE
		respawnGrace = 3,
		-- (polish pass 38) the revive's Renown pop is paid for at most `pair` revives of the same hero every `pairWindow`
		-- s and `hour` revives an hour per helper (PvpRules.reviveRenown): two friends by a robot pack traded a Down and
		-- a revive every 8-9 s for 270-300 Renown a minute, about ten times normal play. The revive itself, its boss
		-- support and its badge count are never capped. NATE TO TUNE
		renownCap = { pair = 2, pairWindow = 600, hour = 10 },
	},
	-- (polish pass 38) a hero whose respawn is its scene's own (a mission pocket's checkpoint or a squadmate, the opening's
	-- beat: SafehouseService.ownRespawn) comes back at once after the count (PvpRules.respawnWait): the 5 s are for the
	-- Defeated screen's safehouse pick, which does nothing there
	respawn = { pve = 5, pvp = 5 },

	-- What a PvP defeat costs: 5% of on-hand Credits above 500, at most 300, to the winner (reward rules apply)
	-- (polish pass 24) at most `perHour` defeats an hour cost Credits (a hero ganked again and again keeps the rest; the
	-- winner is still paid its reward). NATE TO TUNE
	loss = { buffer = 500, share = 0.05, max = 300, perHour = 3 },

	-- Rewards, small on purpose: Fame or Infamy and Credits, no gear
	reward = { fame = 15, credits = { 40, 2 } }, -- Credits 40 + 2 x target level

	-- Bounties (spec Phase 2: "bounties on players (high Infamy and win streaks)"; missions lane sweep 2026-11-22,
	-- Everything Left 358 and 491). Only on a flagged player (PvP stays opt-in): a win streak (PvP wins that paid
	-- in a row this session, with no PvP defeat between) of `streakAt` or more, or a villain at Infamy rank
	-- `infamyRank` or higher, puts a price on them. Every flagged player sees BOUNTY on their plate and a toast
	-- when it is posted or grows. Whoever beats them in PvP is paid it on top of the win (Credits, x the
	-- anti-farming factor, so a traded or farmed win pays nothing) plus fame.bounty Fame or Infamy. The bounty holder
	-- loses nothing extra (a defeat costs what it always did); the streak just ends. Earned only, never sold.
	bounty = {
		streakAt = 3,
		base = 150, -- Credits at the first streak step
		step = 75, -- each win past it
		infamyRank = 7, -- "Big Deal" and up (Config.Pvp.fame.ranks)
		infamy = 200, -- what a notorious villain is worth on its own
		max = 1200, -- (the Fame or Infamy for collecting one is fame.bounty)
	},

	-- Anti-farming
	farm = {
		sameTarget = 2, -- wins on one target that pay, per 30 minutes
		sameWindow = 1800,
		levelGap = 10, -- no rewards when the target is this many levels below
		sameSide = 0.5, -- hero beats hero, villain beats villain
		boss = 0.5, -- PvP inside a world boss fight
		altWins = 3, -- A beat B 3 times and B beat A 3 times ...
		altWindow = 3600, -- ... within 60 minutes: zero both ways, logged for review
		-- (polish pass 24) a winner's paid wins an hour over every target (one player farming a row of alts two wins
		-- each); past it a win pays nothing. NATE TO TUNE
		perHour = 12,
	},
	combatLog = { window = 15, linger = 10 }, -- leaving within 15 s of PvP damage: 10 s in the world, a defeat
	-- the REMATCH ping (spec: Social > Rivalry; WP4, gap G8): after a PvP defeat the loser may ping that winner
	-- once within `offer` s; the winner sees a fixed "X wants a rematch" card for `answer` s; one ping per pair
	-- every `pairGap` s. ACCEPT with both flagged tells both and shows each other's spot (no teleport).
	rematch = { offer = 45, answer = 15, pairGap = 120, spotLife = 10 },

	-- Rings: blue Vigil, red Dread Syndicate (heroes and villains)
	ring = { hero = { 70, 140, 255 }, villain = { 235, 60, 60 } },

	-- Fame (heroes) and Infamy (villains): one bar, the same numbers (spec: Fame and Infamy)
	fame = {
		incident = 5,
		rescue = 2,
		rescueVillain = 3,
		contract = 10,
		mission = 40,
		bossParticipant = 20,
		bossContributor = 30,
		bossMvp = 50,
		pvp = 15,
		bounty = 10, -- on top of the win, for collecting a bounty (bounty.fame)
		control = 8, -- taking a control point for your side (Everything Left 490, Config.Control)
		-- Rank thresholds and rewards. Reward kinds match the unlock tables (titles are M9's title wheel).
		ranks = {
			{ at = 0, reward = { title = "Rookie" } },
			{ at = 100, reward = { title = "Local Name", emote = "Salute" } },
			{ at = 300, reward = { style = "FameRank3" } },
			{ at = 700, reward = { title = "Headliner" } },
			{ at = 1300, reward = { frame = "FameFrame", emote = "Bow" } },
			{ at = 2200, reward = { style = "FameRank6" } },
			{ at = 3500, reward = { title = "Big Deal" } },
			{ at = 5500, reward = { emote = "SuperLanding" } }, -- a landing pose
			{ at = 8500, reward = { style = "FameRank9" } },
			{ at = 13000, reward = { title = "Living Legend", trim = "GoldTrim" } },
		},
	},

	-- Reports and mutes on every name plate. Reasons are preset ids (no typed text).
	report = {
		reasons = { "Cheating", "Griefing", "Bad name or look", "Other" },
		perTarget = 600, -- one report per reporter per target every 10 minutes
		flagAt = 3, -- 3 reports from 3 different accounts ...
		window = 600, -- ... within 10 minutes flags the account for review
	},

	-- Strikes (spec: Anti-exploit checks): 3 in 10 minutes kick with a generic message; repeated kicks
	-- go to the review queue. There is no automatic ban.
	strikes = {
		kickAt = 3,
		window = 600,
		netWeight = 10, -- dropped remote calls: every 10 in a row of a minute count one strike
		reviewAfterKicks = 2, -- kicks on one account (saved) before it lands in the review queue
	},
}
