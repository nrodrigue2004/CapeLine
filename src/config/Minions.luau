-- Summoned minions (nate 2026-11-21 03:08Z approved "Summoned minions (shadow soldiers, plant creatures, bone
-- minions)"; the Nature path's plant creatures first). Server-authoritative: MinionService runs them through
-- Shared.MinionRules (pure, Lune tests it) and sends their state to devices near them; Fx.MinionFx draws them.
-- A minion walks to the nearest robot near its hero, bites or slams it (CombatService.minionHit: the hero's own
-- power, so it scales with level and gear), and robots fight back: it is one of the "heroes" EnemySim aims at
-- (HeroService decoys), so robots chase it and their hits wear it down. It ends when its time runs out, its health
-- is gone, its hero leaves, falls or is Downed, or it strays past `leash` from its hero. Never hits players (PvP
-- stays hero against hero). Budgets keep phones light: few per hero, a cap per server, a short list a tick, a
-- small part-built body per minion and a draw cap per preset on every device. (tune)
return {
	perHero = 5, -- every kind together (Sprout Brood's 3, or 4 with Bigger Brood, plus the super's Elder Treant)
	serverCap = 24, -- every hero's together; a new one past it replaces the caster's own oldest first
	tick = 0.1, -- the server steps and sends them 10 times a second
	sendRadius = 260, -- devices this close get them (and the caster's own always)
	-- what a device draws (Fx.MinionFx): the nearest so many by preset, and the rest not at all
	draw = { low = 6, medium = 12, high = 20 },
	-- the robots' aim (EnemySim): a minion counts as a hero they may pick when it is the nearest
	kinds = {
		-- Sprout Brood: knee-high sprouts with a leaf crest and a snapping bud for a head
		sprout = {
			id = 1,
			name = "Sproutling",
			health = 0.2, -- a share of its hero's max health
			speed = 24, -- studs a second
			reach = 5, -- it bites from this close
			every = 0.8, -- a bite this often
			aggro = 40, -- it picks robots this close to it
			leash = 70, -- it never strays farther than this from its hero (past it: home, or gone at 2x)
			follow = 7, -- with nothing to fight it trots this close behind its hero
			scale = 1,
			rise = 0.6, -- seconds it takes to sprout out of the ground before it moves
		},
		-- Elderwood Rising (the super): a hulking tree creature that steps out of the great trunk and slams
		elder = {
			id = 2,
			name = "Elder Treant",
			health = 0.8,
			speed = 15,
			reach = 9,
			every = 1.3,
			aggro = 55,
			leash = 80,
			follow = 10,
			scale = 2.6,
			rise = 1.2,
			slam = 9, -- its slam hits everything this close to where it lands (and breaks the ground there)
			slamStruct = 900, -- structure damage a slam (Destruction pillar: a treant's slam cracks the street)
		},
	},
}
