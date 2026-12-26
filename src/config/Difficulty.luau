-- Difficulty: one place for how hard the whole game is (nate 2026-12-25: "Game is slightly too easy"). Pure data;
-- Shared.DifficultyRules turns it into numbers for a robot, a boss or a squad at a level. Nothing changes up to level
-- `from` (the prologue and a new hero's first missions stay as welcoming as they were); it eases in to its full value
-- at level `full`. It never touches ordinary robots' health or damage (they are there to be scattered): it is in the
-- special types, the elites, the mini villains and finales, the scripted mission bosses, how fast and how well robots
-- attack, and how mixed a squad is. `on = false` puts the old game back. The world bosses have their own numbers
-- (Config.Boss). NATE TO TUNE
return {
	on = true,
	from = 3,
	full = 14,
	-- by what a robot is (DifficultyRules.classOf): its health and damage times this, and its attacks this much more often
	grunt = { hp = 1, dmg = 1, pace = 1.12 }, -- Crane Troopers, Burglar Bots, swarms
	special = { hp = 1, dmg = 1.1, pace = 1.15 }, -- the ones with a trick: brutes, snipers, bombers, bearers, medics
	elite = { hp = 1.1, dmg = 1.2, pace = 1.2 }, -- Null Sentinels and Captains
	boss = { hp = 1.02, dmg = 1.2, pace = 1.18 }, -- the famous fakes, side quest finales, the evil twin
	specialHp = 160, -- an ordinary robot with at least this much health (or a trick of its own) counts as special
	-- the scripted mission bosses (Config.Story.bossScripts): the wait between their attacks and what a strike takes
	script = { gap = 0.84, hurt = 1.12 },
	-- how well they fight (Shared.SquadSim): their aim's reaction time, how often they sidestep, how fast they surround
	brain = { react = 0.85, dodge = 1.4, flank = 1.8 },
	variety = 1.4, -- how much more often a squad's robot is swapped for a special type (Config.Enemies.variety)
}
