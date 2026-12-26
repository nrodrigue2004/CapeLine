--!strict
-- DifficultyRules: Config.Difficulty as numbers (nate 2026-12-25: the whole game a little harder, from one place). How
-- much of it counts at a level, what kind of robot one is, and what that makes of its health, damage, attack pace, aim,
-- a squad's mix and a scripted boss's rhythm. Pure: EnemySim, SquadSim, EnemyVariety, Formulas, FakeBoss and
-- MissionService ask it; Lune tests it.

local DifficultyRules = {}

export type Mult = { hp: number, dmg: number, pace: number }

-- How much of the raise counts at a level: 0 up to `from`, eased to 1 at `full`
function DifficultyRules.share(Config: any, level: number?): number
	local D = Config.Difficulty
	if not D or not D.on then
		return 0
	end
	local x = math.clamp(((level or 1) - D.from) / math.max(1, D.full - D.from), 0, 1)
	return x * x * (3 - 2 * x)
end

-- What an enemy is: "boss" (a mini villain, a finale), "elite", "special" (a trick of its own) or "grunt"
function DifficultyRules.classOf(Config: any, cfg: any): string
	if cfg.boss or cfg.miniBoss or cfg.twin or cfg.fake then
		return "boss"
	elseif cfg.elite then
		return "elite"
	elseif cfg.ai ~= "swarm" and cfg.ai ~= "thief" and (cfg.hp or 0) >= Config.Difficulty.specialHp then
		return "special"
	end
	return "grunt"
end

local function ease(share: number, full: number): number
	return 1 + (full - 1) * share
end

-- What a robot of this kind is multiplied by at its level; nil when nothing changes
function DifficultyRules.of(Config: any, cfg: any, level: number?): Mult?
	local s = DifficultyRules.share(Config, level)
	if s <= 0 then
		return nil
	end
	local row = Config.Difficulty[DifficultyRules.classOf(Config, cfg)]
	return { hp = ease(s, row.hp), dmg = ease(s, row.dmg), pace = ease(s, row.pace) }
end

function DifficultyRules.hp(Config: any, cfg: any, level: number?): number
	local m = DifficultyRules.of(Config, cfg, level)
	return if m then m.hp else 1
end

-- A robot's next attack comes sooner: a wait set this tick (it was `was`, it is `at` now) shortened by its pace
function DifficultyRules.sooner(pace: number, now: number, was: number, at: number): number
	if at <= was or at <= now or at == math.huge then
		return at
	end
	return now + (at - now) / pace
end

-- The squad brain at a level: its reaction time's and its sidestep chance's multipliers
function DifficultyRules.brain(Config: any, level: number?): (number, number)
	local s = DifficultyRules.share(Config, level)
	if s <= 0 then
		return 1, 1
	end
	local B = Config.Difficulty.brain
	return ease(s, B.react), ease(s, B.dodge)
end

-- How fast robots on the same hero spread round it (Shared.SquadSim's flank)
function DifficultyRules.flank(Config: any, level: number?): number
	local D = Config.Difficulty
	return if D then ease(DifficultyRules.share(Config, level), D.brain.flank) else 1
end

function DifficultyRules.variety(Config: any, level: number?): number
	return ease(
		DifficultyRules.share(Config, level),
		if Config.Difficulty then Config.Difficulty.variety else 1
	)
end

-- A scripted mission boss at a level: the wait between its attacks and its strikes' share, both as multipliers
function DifficultyRules.script(Config: any, level: number?): (number, number)
	local s = DifficultyRules.share(Config, level)
	if s <= 0 then
		return 1, 1
	end
	local S = Config.Difficulty.script
	return ease(s, S.gap), ease(s, S.hurt)
end

return DifficultyRules
