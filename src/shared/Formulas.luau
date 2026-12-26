--!strict
-- Formulas: every stat and damage formula in the spec (Damage and stats formulas, Stats, Enemies). Pure, so
-- the server, the client's predicted numbers and the Lune tests all use the same maths.

local DifficultyRules = if script
	then require(script.Parent.DifficultyRules)
	else (require :: any)("./DifficultyRules")
local Formulas = {}

local function cfgOf(config: any): any
	return config
end

-- Power(L) = 30 + 6 x L + Might
function Formulas.power(config: any, level: number, might: number?): number
	local s = cfgOf(config).Stats.power
	return s.base + s.perLevel * level + (might or 0)
end

-- Health(L) = (400 + 25 x L + 5 x Vitality) x class HP mult
function Formulas.health(config: any, level: number, vitality: number?, classId: string?): number
	local s = config.Stats.health
	local class = config.Classes[classId or config.Classes.default]
	local mult = if class then class.healthMult else 1
	return math.floor((s.base + s.perLevel * level + s.perVitality * (vitality or 0)) * mult + 0.5)
end

-- Cooldown reduction = Focus / (Focus + 400), capped 40%
function Formulas.cooldownReduction(config: any, focus: number): number
	local s = config.Stats.focus
	if focus <= 0 then
		return 0
	end
	return math.min(s.cap, focus / (focus + s.k))
end

-- Crit chance = Precision / (Precision + 600), capped 50%
function Formulas.critChance(config: any, precision: number): number
	local s = config.Stats.precision
	if precision <= 0 then
		return 0
	end
	return math.min(s.cap, precision / (precision + s.k))
end

-- CC duration multiplier = 1 - Resolve / (Resolve + 500), minimum 0.5
function Formulas.ccMultiplier(config: any, resolve: number): number
	local s = config.Stats.resolve
	if resolve <= 0 then
		return 1
	end
	return math.max(s.floor, 1 - resolve / (resolve + s.k))
end

-- Damage = Power x ability coeff x class mult x (1 + 0.5 if crit) x (1 - mitigation)
function Formulas.damage(
	config: any,
	power: number,
	coeff: number,
	classId: string?,
	crit: boolean?,
	mitigation: number?
): number
	local class = config.Classes[classId or config.Classes.default]
	local classMult = if class then class.damageMult else 1
	local critMult = if crit then 1 + config.Stats.precision.critBonus else 1
	local mit = math.clamp(mitigation or 0, 0, 0.9)
	return power * coeff * classMult * critMult * (1 - mit)
end

-- (polish pass 23) the typical hero's damage a second at a level against level 20's: Config.Boss.hp.curve (fitted by
-- polish pass 20 to tests/balance_sim.luau Sim.typical: the 28 paths' typical builds and gear), read between its
-- points and on past the last two. The one curve every robot, world boss and breakable target follows
-- (BossMath.hpScale, IncidentPlan.targetHp, Formulas.robotScale). nil when the config has no curve.
function Formulas.heroCurve(config: any, level: number): number?
	local hp = config.Boss and config.Boss.hp
	local curve = hp and hp.curve
	if not curve or #curve < 2 then
		return nil
	end
	local L = math.max(1, level)
	local n = #curve
	local i = 1
	while i < n - 1 and L > curve[i + 1][1] do
		i += 1
	end
	local a, c = curve[i], curve[i + 1]
	local f = (L - a[1]) / (c[1] - a[1])
	if L < a[1] then
		f = 0
	end
	return math.max(0.01, a[2] + (c[2] - a[2]) * f)
end

-- (polish pass 23) a level scale on the one robot curve: 1 + perLevel x (L - 1) up to Enemies.scale.curve.from (15);
-- past it the typical hero's damage growth (Formulas.heroCurve) raised to curve.follow (0.9). Without a curve row, the
-- straight line. Robots use perLevel = Enemies.scale.hpPerLevel (Formulas.robotScale); the War-Frame its own 10%.
function Formulas.curveScale(config: any, level: number, perLevel: number): number
	local function linear(L: number): number
		return 1 + perLevel * (L - 1)
	end
	local c = config.Enemies.scale.curve
	if not c or level <= c.from then
		return linear(level)
	end
	local at, from = Formulas.heroCurve(config, level), Formulas.heroCurve(config, c.from)
	if not at or not from then
		return linear(level)
	end
	return linear(c.from) * math.max(1, at / from) ^ (c.follow or 1)
end

-- (polish pass 23) every robot's health multiplier at a level: the old 6% a level, 1 + hpPerLevel x (L - 1), up to
-- scale.curve.from (15); past it the typical hero's damage growth raised to scale.curve.follow (0.9), so a robot of the
-- hero's level takes about as long to beat at 40 as at 15 (a little less: the heroes keep a tenth of their growth as
-- felt progress). Was 6% a level everywhere (2.7 times from 5 to 40) while the typical hero's damage grows 14 times:
-- street, story and side quest robots melted past 20 (a Burglar Bot 0.42 s at 15, 0.15 s at 40). Folds polish pass
-- 22's incident, event and contract multiplier (IncidentPlan.squadMult) into the one curve.
function Formulas.robotScale(config: any, level: number): number
	return Formulas.curveScale(config, level, config.Enemies.scale.hpPerLevel)
end

-- Enemy HP x the level scale (Formulas.robotScale: 6% a level to 15, then the heroes' damage curve)
function Formulas.enemyHealth(config: any, kind: string, zoneLevel: number): number
	local e = config.Enemies[kind]
	-- (2026-12-25, nate's overhaul doc 3H: "weak robots break in one or two hits in crowds") the rank and file's share
	local fodder = config.Brawl and config.Brawl.fodder.hp[kind] or 1
	-- (2026-12-25) the elites' and the mini villains' share of the difficulty curve (Config.Difficulty)
	return math.floor(
		e.hp * fodder * Formulas.robotScale(config, zoneLevel) * DifficultyRules.hp(config, e, zoneLevel)
			+ 0.5
	)
end

-- Enemy damage = (20 + 4 x level) x coeff
function Formulas.enemyDamage(config: any, kind: string, zoneLevel: number): number
	local e = config.Enemies[kind]
	local s = config.Enemies.scale
	return (s.dmgBase + s.dmgPerLevel * zoneLevel) * e.coeff
end

-- (polish pass 42) the level a gap-ruled robot fights a hero at: gap.gap levels above the hero, never under gap.floor
-- (the zone floor where it stands: a hero who walks into a harder area still meets it) plus gap.extra (a Heroic or
-- elite robot's own levels over its activity, kept for everyone); nil when the robot is not above that (as it is).
-- With only gap.gap: pass 9's rule (hero + gap).
function Formulas.gapLevel(robotLevel: number, heroLevel: number, gap: any?): number?
	if not gap then
		return nil
	end
	local at = math.max(heroLevel + gap.gap, gap.floor or -math.huge) + (gap.extra or 0)
	if robotLevel <= at then
		return nil
	end
	return at
end

-- (polish pass 9) a robot's hit on a hero far below it (an event's robots stand at the server's median level): a hero
-- more than gap.gap levels under the robot takes the hit as from a robot gap.gap levels above the hero
-- (polish pass 42: gap.floor and gap.extra, Formulas.gapLevel; incident and contract robots, a low squadmate)
function Formulas.gapDamage(
	config: any,
	amount: number,
	robotLevel: number,
	heroLevel: number,
	gap: any?
): number
	local at = Formulas.gapLevel(robotLevel, heroLevel, gap)
	if not at or amount <= 0 then
		return amount
	end
	local s = config.Enemies.scale
	return amount * (s.dmgBase + s.dmgPerLevel * at) / (s.dmgBase + s.dmgPerLevel * robotLevel)
end

-- (polish pass 23) the other half of the same rule: a hero more than gap.gap levels under an event's robot hits it as if
-- it stood gap.gap levels above the hero (its health on the one robot curve, Formulas.robotScale), so a new hero
-- beside a level 30 event's robots beats one in about the time a robot 4 levels up takes. Was: the curve grew a level
-- 30 robot 1.6 times past the old 6% a level, and a level 5 hero took 2.8 s a Burglar Bot (0.8 s at its own level).
function Formulas.gapHit(
	config: any,
	amount: number,
	robotLevel: number,
	heroLevel: number,
	gap: any?
): number
	local at = Formulas.gapLevel(robotLevel, heroLevel, gap)
	if not at or amount <= 0 then
		return amount
	end
	return amount * Formulas.robotScale(config, robotLevel) / Formulas.robotScale(config, at)
end

-- Effective cooldown after Focus and the class modifier
function Formulas.cooldown(config: any, base: number, focus: number, classId: string?): number
	if base <= 0.5 then
		return base -- basics keep their fire rate
	end
	local class = config.Classes[classId or config.Classes.default]
	local classMod = if class and class.cooldowns then class.cooldowns else 0
	return base * (1 - Formulas.cooldownReduction(config, focus)) * (1 + classMod)
end

return Formulas
