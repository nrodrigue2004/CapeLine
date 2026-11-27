-- The power path balance sim (polish pass 13, 2026-11-24): a pure model over the real data (Config.Abilities,
-- AbilityRules.effective, CastPlan's geometry, Formulas, GearMath, MorphRules) that measures every power path at a
-- level with a typical build: single-target damage a second, crowd damage a second against a 6-robot squad, time to
-- kill each story boss kind, survivability (effective health over a minute with the path's own defences) and
-- mobility (studs a second its travel moves cover). Used by tests/polish_pass13_test.luau; BALANCE_REPORT=1 prints
-- the table. Every number here is a model of play, not the server: what it pins is how the paths compare.
--
-- The model:
-- * the hero: its archetype's multipliers and passive, Power(L) plus typical gear's Might (7 pieces at the hero's
--   level: Uncommon at 5, Rare at 15, Epic at 25, Legendary at 40, upgraded 0/2/4/6, the main stat 70% and the rest
--   split over Might, Focus, Precision and Vitality), crits from Precision, cooldowns from Focus
-- * ranks: 1 at level 5, 2 at 15, 3 at 25 (the better rank 3 mod for the fight), 5 at 40; the super at rank 1 at 25,
--   2 at 40 (the better mod); the loadout: the best skills for the fight within the slots and the 52-point cap
-- * a fight: a 0.1 s step rotation over `seconds`: power buffs when ready, then the ready skill or super that deals
--   the most, else the basic (combo strings at their mean); charge-ups charged when that beats the basic; Awakening
--   fills from hits and runs 15 s; casts take their wind-up, channel or hold; hits land after their delay
-- * the crowd: six robots (a centre and five round it at 6 studs), the hero standing where the cast hits the most;
--   fields that do not hold robots keep 70% of their ticks (robots walk out), bosses keep 85%
-- * survivability: max health over a minute of a fixed incoming damage, with mitigation, resist, shields, heals,
--   regen, drains, dodges, stealth and decoys at their uptime (skills ready from the start), stuns on the attacker
--   counting at half (bosses resist half)

local AbilityRules = require("../src/shared/AbilityRules")
local CastPlan = require("../src/shared/CastPlan")
local Formulas = require("../src/shared/Formulas")
local GearMath = require("../src/shared/GearMath")
local MorphRules = require("../src/shared/MorphRules")

local Sim = {}

Sim.LEVELS = { 5, 15, 25, 40 }
-- story boss kinds for the time-to-kill table: a flyer, a walking tank, a duellist, a big brute (Config.Enemies)
Sim.BOSSES = {
	{ id = "flyer", enemy = "Radiant", meleeUptime = 0.7, rangedUptime = 0.85 },
	{ id = "tank", enemy = "Bulwark", meleeUptime = 0.9, rangedUptime = 0.85 },
	{ id = "duelist", enemy = "EvilTwin", meleeUptime = 0.8, rangedUptime = 0.8 },
	{ id = "brute", enemy = "WindupGiant", meleeUptime = 0.85, rangedUptime = 0.9 },
}
Sim.BOSS_HP_MULT = 3
Sim.EVADE = 0.45 -- the most one skill's stealth and decoys cut what the hero takes
Sim.KEEP_FLOOR = 0.25 -- every cut together keeps at least this share of the damage -- a mid story boss (Config.Story hpMult runs 0.9 to 11)

local GEAR = {
	[5] = { tier = "Uncommon", up = 0 },
	[15] = { tier = "Rare", up = 2 },
	[25] = { tier = "Epic", up = 4 },
	[40] = { tier = "Legendary", up = 6 },
}

local HOLD = { root = true, pull = true, stun = true, float = true, toy = true, freeze = true }
local CC_WEIGHT = {
	stun = 1,
	root = 0.8,
	freeze = 1,
	float = 0.9,
	toy = 0.9,
	knockup = 0.8,
	fear = 0.8,
	pull = 0.4,
	knockback = 0.3,
	blind = 0.5,
	slow = 0.25,
}

-- typical gear stats at a level (path-neutral)
function Sim.gear(Config: any, level: number): { [string]: number }
	local g = GEAR[level]
	if not g then
		local best = 5
		for l in GEAR do
			if l <= level and l > best then
				best = l
			end
		end
		g = GEAR[best]
	end
	local G = Config.Gear
	local stats = { Might = 0, Vitality = 0, Focus = 0, Precision = 0, Resolve = 0 }
	local spread = { "Might", "Focus", "Precision", "Vitality" }
	local mult = GearMath.upgradeMult(Config, g.up)
	for _, slot in G.slotOrder do
		local main = G.slots[slot].main
		if main then
			local budget = GearMath.baseBudget(Config, slot, g.tier, level) * mult
			local nb = G.tiers[g.tier].bonus
			local mainPart = if nb > 0 then budget * G.budget.mainShare else budget
			stats[main] += mainPart
			for _, name in spread do
				stats[name] += (budget - mainPart) / #spread
			end
		end
	end
	return stats
end

function Sim.hero(Config: any, set: string, level: number): any
	local classId = AbilityRules.archetypeOf(Config, set) :: string
	local gear = Sim.gear(Config, level)
	local power = Formulas.power(Config, level, gear.Might)
	local crit = Formulas.critChance(Config, gear.Precision)
	return {
		set = set,
		classId = classId,
		class = Config.Classes[classId],
		level = level,
		gear = gear,
		power = power,
		crit = crit,
		critMult = 1 + crit * Config.Stats.precision.critBonus,
		maxHealth = Formulas.health(Config, level, gear.Vitality, classId),
		focus = gear.Focus,
		skillRank = if level >= 40 then 5 elseif level >= 25 then 3 elseif level >= 15 then 2 else 1,
		superRank = if level >= 40 then 2 else 1,
	}
end

-- the path's skills and super (not weapons)
function Sim.rows(Config: any, set: string): ({ any }, any?, any)
	local skills, super, basic = {}, nil, nil
	for _, r in Config.Abilities.list do
		if r.set == set then
			if r.slot == "skill" then
				table.insert(skills, r)
			elseif r.slot == "super" then
				super = r
			elseif r.slot == "basic" then
				basic = r
			end
		end
	end
	table.sort(skills, function(a, b)
		return a.num < b.num
	end)
	return skills, super, basic
end

---------------------------------------------------------------------------
-- geometry: how many robots one cast reaches (CastPlan over a fixed squad)
---------------------------------------------------------------------------

local OPEN = {
	los = nil,
	rayDist = function(_ox, _oy, _oz, _dx, _dy, _dz, max)
		return max
	end,
	groundY = function()
		return 1.5
	end,
}

local function squad(at: number): { any }
	local out = { { id = 1, x = 0, y = 3, z = at, r = 1.5 } }
	for i = 1, 5 do
		local a = (i - 1) / 5 * math.pi * 2
		table.insert(out, { id = i + 1, x = math.sin(a) * 6, y = 3, z = at + math.cos(a) * 6, r = 1.5 })
	end
	return out
end
local SPOTS = { 0, 4, 8, 12, 18, 25, 35, 45 }

-- hits of one area at a point among the squad standing at `at`
local function areaCount(x: number, z: number, radius: number, cands: { any }): number
	return #CastPlan.area(x, 3, z, radius, cands, nil)
end

-- The cast's direct hits: (sum of coefficients over the targets, count, the point the effect lands at) in the crowd
-- at its best spot; for the single target, 1 hit at the row's coeff
local function directHits(eff: any, crowd: boolean, step: number?): (number, number, number, number)
	if not crowd then
		local coeff = eff.coeff or 0
		if eff.hits then
			coeff = eff.hits[step or 1] * (eff.coeff / eff.hits[1])
		end
		return coeff, (if coeff > 0 then 1 else 0), 0, 8
	end
	local best, bestN, bx, bz = -1, 0, 0, 0
	for _, at in SPOTS do
		local cands = squad(at)
		local plan = CastPlan.build(eff, 0, 3, 0, 0, 0, 1, 1, cands, OPEN, { comboStep = step })
		if plan then
			local sum, n = 0, 0
			if plan.shape == "leap" or plan.shape == "throw" then
				local cx, cz = 0, math.min(at, eff.range or at)
				local list = CastPlan.area(cx, 3, cz, eff.radius or 8, cands, nil)
				n = #list
				sum = n * (eff.coeff or 0)
				if plan.shape == "throw" and n == 0 and at <= (eff.range or 30) then
					n, sum = 1, eff.coeff or 0
				end
				plan.cx, plan.cz = cx, cz
			else
				for _, h in plan.hits do
					sum += h.coeff
					n += 1
				end
				if plan.channel then
					n = #plan.channel.ids
					sum = n * (eff.coeff or 0)
				end
			end
			local px = plan.cx or plan.ex or 0
			local pz = plan.cz or plan.ez or at
			if plan.shape == "bolt" or plan.shape == "chain" then
				px, pz = 0, at
			end
			if plan.field then
				px, pz = plan.field.x, plan.field.z
				if eff.at == "aim" then
					pz = math.min(at, eff.range or 60)
				end
				local r = eff.radius or 8
				local k = areaCount(px, pz, r, cands)
				sum, n = 0, k -- fields: their ticks do the damage
			end
			-- prefer more hits, then the spot nearest the hero
			local score = sum + n * 0.001
			if plan.field then
				score = n
			end
			if score > best then
				best, bestN, bx, bz = score, n, px, pz
				if plan.field then
					best = n
				end
			end
		end
	end
	if eff.shape == "field" or eff.shape == "buff" then
		return 0, bestN, bx, bz
	end
	return math.max(0, best - bestN * 0.001), bestN, bx, bz
end

-- robots an area of `radius` round the squad's middle reaches (end blasts, drops, delayed blasts, landings)
local function areaAt(radius: number?, crowd: boolean): number
	if not crowd then
		return 1
	end
	return areaCount(0, 20, radius or 8, squad(20))
end

---------------------------------------------------------------------------
-- one cast: what it does over time
---------------------------------------------------------------------------

-- outcome = { busy, events = { { t, coeff (summed over targets), hits, kind } }, buffs = { { kind, value, dur } },
--   debuffs = { { kind, value, dur } }, cc = weighted CC seconds, travel = studs }
function Sim.outcome(Config: any, eff: any, crowd: boolean, step: number?): any
	local o = { busy = 0.4, events = {}, buffs = {}, debuffs = {}, cc = 0, travel = 0, form = false }
	local function ev(t: number, coeff: number, hits: number, kind: string?)
		if coeff > 0 and hits > 0 then
			table.insert(
				o.events,
				{ t = t, coeff = coeff, hits = hits, kind = kind or "direct", slot = eff.slot }
			)
		end
	end
	local delay = (eff.cast or 0)
	o.busy += eff.cast or 0
	local shape = eff.shape
	local coeffSum, n, _px, _pz = directHits(eff, crowd, step)
	local hold = if crowd then 0.7 else 0.85
	if eff.status and HOLD[eff.status] then
		hold = 1
	end
	if eff.at == "self" then
		hold = if crowd then 0.85 else 1
	end
	-- CC seconds (weighted) on what it hit
	local function cc(status: string?, dur: number?, hits: number)
		if status and dur and CC_WEIGHT[status] then
			o.cc += CC_WEIGHT[status] * dur * hits
		end
	end

	if shape == "field" then
		local ticks = math.floor((eff.duration or 0) / (eff.tick or 1) + 0.5)
		local per = if eff.single then 1 else n
		if not crowd then
			per = 1
		end
		for k = 1, ticks do
			ev(delay + k * (eff.tick or 1), (eff.coeff or 0) * per * hold, per, "tick")
		end
		cc(eff.status, math.min(eff.duration or 0, (eff.statusDur or eff.tick or 0.5) * ticks), per)
		if eff.endCoeff then
			local en = if crowd then n else 1
			ev(delay + (eff.duration or 0), eff.endCoeff * en, en, "end")
			cc(eff.endStatus, eff.endStatusDur, en)
		end
	elseif eff.channel then
		local ticks = eff.channel
		local per = if crowd then math.max(1, n) else 1
		for k = 1, ticks do
			ev(delay + k * (eff.tick or 0.25), (eff.coeff or 0) * per, per, "tick")
		end
		o.busy += ticks * (eff.tick or 0.25)
		cc(eff.status, (eff.tick or 0.25) * ticks, per)
		if eff.endCoeff then
			ev(delay + ticks * (eff.tick or 0.25), eff.endCoeff * per, per, "end")
			cc(eff.endStatus, eff.endStatusDur, per)
		end
	elseif eff.hold and eff.tick then
		-- a held beam or breath (Searing Gaze, Rime Breath)
		local ticks = math.floor(eff.hold / eff.tick + 0.5)
		local per = if crowd then math.max(1, n) else 1
		for k = 1, ticks do
			ev(delay + k * eff.tick, (eff.coeff or 0) * per, per, "tick")
		end
		o.busy += eff.hold
		cc(eff.status, eff.hold, per)
		if eff.freezeDur then
			cc("freeze", eff.freezeDur, per)
			-- a hard hit shatters the ice: one shatter a breath, the size of the next skill hit
			ev(delay + eff.hold + 0.5, (eff.shatter or 1) * 1.0, per, "end")
		end
	else
		local t = delay + (eff.time or 0)
		if shape == "leap" or shape == "throw" then
			t = delay + (eff.time or 0.5)
		end
		local direct = coeffSum
		local hits = n
		if shape == "buff" then
			direct, hits = 0, 0
		end
		ev(t, direct, hits)
		cc(eff.status, eff.statusDur, hits)
		cc(eff.status2, eff.status2Dur, hits)
		if eff.followUp and hits > 0 then
			ev(t + 0.3, (eff.coeff or 0) * eff.followUp, 1)
		end
		if eff.echo and type(eff.echo) == "number" and hits > 0 then
			ev(t + 0.5, direct * eff.echo, hits)
		end
		if eff.endCoeff and shape ~= "buff" then
			local r = eff.endRadius
			local en = if r then areaAt(r, crowd) else (if crowd then math.max(1, hits) else 1)
			ev(t + (eff.statusDur or 1), eff.endCoeff * en, en, "end")
		end
		if eff.fieldCoeff then
			local fn = areaAt(eff.radius, crowd)
			for k = 1, math.floor((eff.fieldDur or 3) / 0.5) do
				ev(t + k * 0.5, eff.fieldCoeff * fn * hold, fn, "tick")
			end
		end
		if eff.landCoeff then
			local ln = areaAt(eff.landRadius, crowd)
			ev(t + 0.8, eff.landCoeff * ln, ln, "end")
		end
		if eff.returnCoeff then
			local rn = areaAt(eff.returnRadius, crowd)
			ev(t + (eff.duration or 5), eff.returnCoeff * rn, rn, "end")
		end
		if eff.time then
			o.busy += eff.time
		end
	end
	-- delayed blasts, drops, clashes
	if eff.delayCoeff then
		local dn = areaAt(eff.delayRadius, crowd)
		ev(delay + (eff.delay or 2), eff.delayCoeff * dn, dn, "end")
		cc(eff.delayStatus, eff.delayStatusDur, dn)
	end
	if eff.dropCoeff then
		local dn = areaAt(eff.dropRadius, crowd)
		ev(delay + (eff.dropDelay or 1), eff.dropCoeff * dn, dn, "end")
	end
	if eff.clashCoeff and crowd then
		-- Polarity Flip: robots flung together clash (the flipped ones, two by two)
		local fn = math.min(eff.flip or 3, areaAt(eff.flipRadius, crowd))
		ev(delay + (eff.flipTime or 0.55) + 0.3, eff.clashCoeff * fn, fn, "end")
		cc("stun", eff.clashStun, fn)
	end
	if eff.hfCoeff and crowd then
		-- Override: the hacked robot shoots its squad
		local hn = math.max(0, areaAt(eff.hfRadius, crowd) - 1)
		for k = 1, math.floor((eff.hfDur or 6) / (eff.hfTick or 1)) do
			ev(delay + k * (eff.hfTick or 1), eff.hfCoeff * math.min(1, hn), math.min(1, hn), "tick")
		end
	end
	if eff.burn and eff.burnCoeff then
		-- burning: a tick every Combat.sweep.burn.every s for `burn` s on what it hit (Soul Flame spreads)
		local every = Config.Combat.sweep.burn.every
		local bn = if crowd then math.max(1, n) else 1
		if eff.spread and crowd then
			bn = math.min(eff.burnMax or 6, areaAt(eff.spread, crowd))
			every = 1 -- Soul Flame ticks once a second and jumps
		end
		for k = 1, math.floor(eff.burn / every) do
			ev(delay + k * every, eff.burnCoeff * bn, bn, "tick")
		end
		if eff.pyreCoeff and crowd then
			ev(delay + eff.burn, eff.pyreCoeff * areaAt(eff.pyreRadius, crowd), 1, "end")
		end
	end
	if eff.rust and eff.rustCoeff then
		for k = 1, (eff.rustTicks or 4) do
			ev(
				delay + k * ((eff.rustDur or 5) / (eff.rustTicks or 4)),
				eff.rustCoeff * math.max(1, n),
				math.max(1, n),
				"tick"
			)
		end
		table.insert(o.debuffs, { kind = "amp", value = eff.rust, dur = eff.rustDur or 5 })
	end
	if eff.stasis then
		table.insert(o.debuffs, { kind = "amp", value = eff.stasis, dur = eff.statusDur or 2 })
		if eff.stasisCoeff then
			ev(delay + (eff.statusDur or 2), eff.stasisCoeff, 1, "end")
		end
	end
	if eff.expose then
		table.insert(o.debuffs, { kind = "amp", value = eff.expose, dur = eff.exposeDur or 8 })
	end
	if eff.strip then
		table.insert(o.debuffs, { kind = "amp", value = eff.strip, dur = eff.stripDur or 6 })
	end
	if eff.weakSpot then
		table.insert(o.debuffs, { kind = "weak", value = eff.weakBonus or 0, dur = eff.weakSpot })
	end
	-- minions: each hits one robot every `every` s for its time (75% of it fighting)
	if eff.minions then
		local kind = Config.Minions.kinds[eff.minions]
		if kind then
			local count = eff.minionCount or 1
			local dur = eff.minionDur or 10
			-- at most Config.Minions.perHero stand at once: a recast before the last brood ends replaces the oldest
			local live = count * math.max(1, dur / math.max(1, (eff.cd or 10) * 0.75))
			if live > Config.Minions.perHero then
				dur *= Config.Minions.perHero / live
			end
			local swings = math.floor(dur / kind.every * 0.75)
			local per = 1
			local coeff = eff.minionCoeff or 0.4
			if kind.copy then
				-- a mirror copy casts the hero's own moves at Config.Mimic.copy's share of a typical move (coeff 1)
				local C = Config.Mimic.copy
				coeff = math.max(C.minCoeff, (if eff.copySwirl then C.swirlShare else C.share))
			end
			if kind.slam and crowd then
				per = areaAt(kind.slam, crowd)
			end
			for k = 1, swings do
				ev(delay + (kind.rise or 0.5) + k * kind.every, coeff * count * per, count * per, "minion")
			end
		end
	end
	-- recasts and Double Back style recasts: more uses a cooldown
	o.uses = 1 + (if eff.recast then 1 else 0)
	if eff.recasts and shape ~= "launch" then
		o.uses += eff.recasts
	end
	-- buffs
	if eff.buff then
		local b = eff.buff
		if b == "power" or b == "attackSpeed" or b == "mirror" or b == "bright" then
			table.insert(o.buffs, { kind = b, value = eff.value or 0, dur = eff.duration or 0 })
		end
		if b == "parry" then
			-- a riposte when the hero is struck in the window (timed to a boss's tell most of the time)
			local chance = if crowd then 1 else 0.75
			ev(delay + 0.5, (eff.coeff or 0) * chance * (if crowd then areaAt(8, crowd) else 1), 1)
			cc(eff.status, eff.statusDur, 1)
		end
		if b == "kinetic" then
			-- the release: half full on average
			local rn = areaAt((eff.radius or 12) * 1.12, crowd)
			ev(
				delay + (eff.duration or 4),
				(eff.burst or 1) * (1 + (eff.absorbMax or 0) * 0.5) * rn,
				rn,
				"end"
			)
		end
		if b == "guise" and eff.ambush then
			ev(delay + 2, eff.ambush * 1.0, 1)
		end
	end
	if eff.extra then
		for _, x in eff.extra do
			if x[1] == "power" or x[1] == "attackSpeed" or x[1] == "arms" then
				table.insert(o.buffs, { kind = x[1], value = x[2], dur = eff.formDur or eff.duration or 0 })
			end
		end
	end
	if eff.tinyCrit then
		table.insert(
			o.buffs,
			{ kind = "tiny", value = eff.tinyBonus or 0, dur = eff.formDur or eff.duration or 0 }
		)
	end
	if eff.selfBuff == "hidden" then
		table.insert(o.buffs, { kind = "hidden", value = 1, dur = eff.selfDur or 1 })
	end
	if eff.form or eff.adapt or eff.guise or eff.skin or eff.mimicGiant then
		o.form = true
	end
	-- burst on a buff's end (Shatter Shell, Spiked Hide, Final Echo, Psychic Rebound)
	if eff.burst and eff.buff and eff.buff ~= "kinetic" then
		local bn = areaAt(eff.radius or 12, crowd)
		ev(delay + (eff.duration or 4), eff.burst * bn * 0.6, bn, "end")
	end
	-- a skin's slap (Material Skin) and its shed
	if eff.skin then
		local sn = areaAt(eff.radius or 8, crowd)
		ev(delay + 0.2, (eff.coeff or 0) * sn, sn)
		if eff.shed then
			ev(delay + (eff.duration or 10), eff.shed * areaAt((eff.radius or 8) * 1.3, crowd), sn, "end")
		end
	end
	-- the shield's touch (Ice Spikes, Charged Hexes): robots pressing the wall
	if eff.touchCoeff then
		local tn = if crowd then 2 else 0
		for k = 1, math.floor((eff.duration or 5) / 0.5) do
			ev(delay + k * 0.5, eff.touchCoeff * tn * 0.5, tn, "tick")
		end
	end
	-- Burn Bright's overcharge (basic hits detonate) is a buff the rotation reads
	if eff.overcharge then
		table.insert(o.buffs, {
			kind = "overcharge",
			value = eff.value or 0.45,
			dur = eff.duration or 8,
			radius = eff.overRadius or 7,
			max = eff.overMax or 2,
		})
	end
	if eff.travel or shape == "dash" or shape == "leap" or shape == "launch" or shape == "ride" then
		o.travel = Sim.travel(eff)
	end
	return o
end

-- studs one use moves the hero
function Sim.travel(eff: any): number
	local s = eff.shape
	if s == "dash" or s == "leap" then
		return (eff.range or 0) * (1 + (if eff.recast then 1 else 0) + (eff.recasts or 0))
	elseif s == "launch" then
		return ((eff.forward or 0) + (eff.up or 30) * 0.5) * (1 + (eff.recasts or 0))
	elseif s == "ride" then
		return (eff.speed or 90) * (eff.duration or 4) * 0.5
	elseif s == "ramp" then
		return (eff.range or 40) * 1.5
	elseif eff.buff == "speed" then
		return (eff.value or 0.2) * (eff.duration or 5) * 40 + (if eff.zeroG then 150 else 0)
	end
	return 0
end

---------------------------------------------------------------------------
-- the rotation
---------------------------------------------------------------------------

local function effOf(Config: any, hero: any, row: any, modPick: number?): any
	local rank = if row.slot == "super"
		then hero.superRank
		elseif row.slot == "basic" then 1
		else hero.skillRank
	return AbilityRules.effective(Config, row.id, rank, modPick)
end

-- damage a second of the basic (combo strings at their mean) as coefficient x slot multiplier a second
local function basicRate(_Config: any, eff: any, crowd: boolean): (number, number)
	local steps = if eff.hits then #eff.hits else 1
	local sum, hits = 0, 0
	for s = 1, steps do
		local c, n = directHits(eff, crowd, s)
		sum += c
		hits += n
	end
	return sum / steps, hits / steps
end

-- One fight: total damage dealt (in hit points) over `seconds`, with the loadout { rows } and the super (or nil)
function Sim.fight(Config: any, hero: any, loadout: { any }, super: any?, basicRow: any, opts: any): any
	local crowd = opts.crowd == true
	local seconds = opts.seconds or 60
	local targetHp = opts.hp -- stop when it is gone (time to kill)
	local mitig = opts.mitigation or 0
	local hitCap = opts.hitCap -- (polish pass 24, the PvP sim) the most one hit deals before mitigation
	-- (polish pass 24) a hit on a player: robot-only marks (Weak Spot, Echo Pulse, rust, stripped plates) and the
	-- Rogue's Opening crits from stealth do not apply (CombatService.rollDamage, pvp)
	local pvp = opts.pvp == true
	-- weapon moves keep their own numbers (CombatService: Combat.powerDamage is for powers only)
	local PD = if opts.weapon then {} else Config.Combat.powerDamage
	local AW = Config.Abilities.awakening
	local class = hero.class
	local passive = class.passive
	local dt = 0.1
	local cdr = Formulas.cooldownReduction(Config, hero.focus)
	local classCd = class.cooldowns or 0
	local skills = {}
	for _, s in loadout do
		table.insert(
			skills,
			{ row = s.row, eff = s.eff, out = Sim.outcome(Config, s.eff, crowd), readyAt = 0, uses = 0 }
		)
	end
	local sup = nil
	if super then
		sup = {
			row = super.row,
			eff = super.eff,
			out = Sim.outcome(Config, super.eff, crowd),
			readyAt = 0,
			uses = 0,
		}
	end
	local basicEff = AbilityRules.effective(Config, basicRow.id, 1)
	local function basicNow(forms: { [string]: any }, arms: number): any
		local e = table.clone(basicEff)
		if e.set == "Morph" then
			e = MorphRules.apply(Config.Morph, e, forms.form, arms, forms.formEff, false)
		end
		return e
	end
	local pending = {} -- { at, coeff, hits, slot, kind }
	local buffs = {} -- { kind, value, untilT }
	local debuffs = {}
	local t, busyUntil, total = 0, 0, 0
	local meter, awakeUntil = 0, -1
	local adaptUntil = -1
	local forms = {}
	local lastCast = {}
	local log = { casts = {}, basic = 0, by = {} }
	local function buffSum(kind: string, now: number): number
		local v = 0
		for _, b in buffs do
			if b.kind == kind and now < b.untilT then
				v += b.value
			end
		end
		return v
	end
	local function buffGet(kind: string, now: number): any?
		for _, b in buffs do
			if b.kind == kind and now < b.untilT then
				return b
			end
		end
		return nil
	end
	local function amp(now: number): (number, boolean)
		if pvp then
			return 1, false
		end
		local v, weak = 0, false
		for _, d in debuffs do
			if now < d.untilT then
				if d.kind == "amp" then
					v += d.value
				elseif d.kind == "weak" then
					weak = true
					v += d.value
				end
			end
		end
		return 1 + v, weak
	end
	local function hitDamage(coeff: number, slot: string, now: number, kind: string): number
		local critMult = hero.critMult
		local a, weak = amp(now)
		local tiny = buffGet("tiny", now)
		local hidden = not pvp and class.passive.id == "Opening" and buffSum("hidden", now) > 0
		if weak or tiny or hidden then
			critMult = 1 + Config.Stats.precision.critBonus
		end
		local d = hero.power * coeff * class.damageMult * critMult * (PD[slot] or 1)
		if tiny then
			d *= 1 + tiny.value
		end
		d *= a
		d *= 1 + buffSum("power", now)
		if now < awakeUntil then
			d *= 1 + AW.damage
			if slot == "super" then
				d *= 1 + AW.superCoeff
			end
		end
		if passive.id == "Attunement" then
			d *= 1 + passive.bonus / passive.everyNth
		end
		if passive.id == "Adapt" and now < adaptUntil then
			d *= 1 + passive.bonus
		end
		if basicEff.metal and slot == "basic" then
			d *= 1 + basicEff.metal
		end
		if kind == "direct" then
			local m = buffSum("mirror", now)
			if m > 0 then
				d *= 1 + math.min(0.75, m)
			end
		end
		if hitCap then
			d = math.min(d, hitCap)
		end
		return d * (1 - mitig)
	end
	local function gain(slot: string, hits: number)
		if t < awakeUntil then
			return
		end
		local g = if slot == "super"
			then AW.gain.superHit
			elseif slot == "basic" then AW.gain.basicHit
			else AW.gain.skillHit
		meter += g * hits
		if meter >= AW.max then
			meter = 0
			awakeUntil = t + AW.duration
		end
	end
	local function cdOf(entry: any): number
		local cd = Formulas.cooldown(Config, entry.eff.cd, hero.focus, hero.classId)
		local as = buffSum("attackSpeed", t)
		if as > 0 then
			cd /= 1 + as * 0.5
		end
		if t < awakeUntil then
			cd /= AW.cooldownRate
			if entry.row.slot == "super" then
				cd *= AW.superCharge
			end
		end
		return cd
	end
	-- a cast's worth for the pick: its damage now
	local function worth(entry: any): number
		local w = 0
		for _, e in entry.out.events do
			w += e.coeff * (PD[e.slot or "skill"] or 1)
		end
		for _, b in entry.out.buffs do
			if b.kind == "power" then
				w += b.value * b.dur * 6
			elseif b.kind == "attackSpeed" or b.kind == "arms" then
				w += b.value * b.dur * 3
			elseif b.kind == "mirror" then
				w += math.min(0.75, b.value) * b.dur * 4
			elseif b.kind == "overcharge" or b.kind == "tiny" then
				w += b.dur * 3
			end
		end
		for _, d in entry.out.debuffs do
			w += d.value * d.dur * 4
		end
		return w
	end
	local basicC, basicN = basicRate(Config, basicEff, crowd)
	local basicPerSec = basicC * (PD.basic or 1) / (basicEff.cd or 0.5)
	local _ = cdr + classCd
	while t < seconds - 1e-9 do
		-- land pending hits
		for i = #pending, 1, -1 do
			local p = pending[i]
			if p.at <= t + 1e-9 then
				table.remove(pending, i)
				local dmg = hitDamage(p.coeff, p.slot, t, p.kind)
				total += dmg
				log.by[p.src or "basic"] = (log.by[p.src or "basic"] or 0) + dmg
				if p.kind ~= "tick" then
					gain(p.slot, p.hits)
				end
				if targetHp and total >= targetHp then
					return { total = total, time = t, log = log }
				end
			end
		end
		if t >= busyUntil - 1e-9 then
			-- pick: power buffs first, then the most damaging ready skill or the super, else the basic
			local pick, best = nil, 0
			local function consider(entry: any)
				if t + 1e-9 < entry.readyAt then
					return
				end
				-- the most damage for the time it holds the hero (a held beam waits for the quick casts)
				local w = worth(entry) / math.max(0.4, entry.out.busy)
				local isBuff = #entry.out.buffs > 0 and #entry.out.events == 0
				if isBuff then
					-- a buff before damage, unless the same buff still runs
					local still = false
					for _, b in entry.out.buffs do
						if buffGet(b.kind, t) and b.kind ~= "hidden" then
							still = true
						end
					end
					if still then
						return
					end
					w += 1000
				end
				if w > best then
					pick, best = entry, w
				end
			end
			for _, s in skills do
				consider(s)
			end
			if sup then
				consider(sup)
			end
			-- a cast is worth its time against the basic it replaces (buffs always are)
			local busyOf = if pick then math.max(0.4, pick.out.busy) else 0
			if pick and (best >= 1000 or best * busyOf > basicPerSec * busyOf * 0.9) then
				local o = pick.out
				local charged = 1
				local extraBusy = 0
				local row = pick.row
				if row.charge then
					local sum = 0
					for _, e in o.events do
						sum += e.coeff * (PD[e.slot or "skill"] or 1)
					end
					local gainC = (row.charge.mult - 1) * sum
					if gainC > basicPerSec * row.charge.max then
						charged, extraBusy = row.charge.mult, row.charge.max
					end
				end
				-- (nate 2026-11-24) a skill borrowed from another archetype hits at Abilities.crossDamage (CombatService)
				local cross = AbilityRules.crossMult(Config, row, hero.set)
				for _, e in o.events do
					table.insert(pending, {
						at = t + extraBusy + e.t,
						coeff = e.coeff * cross * (if e.kind == "direct" or e.kind == "end"
							then charged
							else 1),
						hits = e.hits,
						slot = e.slot or "skill",
						kind = e.kind,
						src = row.id,
					})
				end
				for _, b in o.buffs do
					table.insert(buffs, {
						kind = b.kind,
						value = b.value,
						untilT = t + extraBusy + b.dur,
						radius = b.radius,
						max = b.max,
					})
				end
				for _, d in o.debuffs do
					table.insert(debuffs, { kind = d.kind, value = d.value, untilT = t + d.dur })
				end
				if o.form and passive.id == "Adapt" then
					adaptUntil = t + passive.duration
				end
				if pick.eff.form then
					if pick.eff.form ~= "tiny" then
						-- a new form ends the tiny one and its crits (HeroService.setForm)
						for _, b in buffs do
							if b.kind == "tiny" then
								b.untilT = t
							end
						end
					end
					forms.form = pick.eff.form
					forms.formEff = pick.eff
					forms.untilT = t + (pick.eff.formDur or pick.eff.duration or 0)
				end
				pick.uses += 1
				log.casts[row.id] = (log.casts[row.id] or 0) + 1
				if pick.uses < o.uses then
					pick.readyAt = t + 0.6
				else
					pick.uses = 0
					pick.readyAt = t + cdOf(pick)
				end
				busyUntil = t + o.busy + extraBusy
				lastCast[row.id] = t
			else
				-- the basic (its form, Many Arms)
				if forms.untilT and t >= forms.untilT then
					forms.form, forms.formEff = nil, nil
				end
				local arms = math.floor(buffSum("arms", t) + 0.5)
				local be = basicNow(forms, arms)
				local c, nh = basicC, basicN
				if be ~= basicEff then
					c, nh = basicRate(Config, be, crowd)
				end
				local as = buffSum("attackSpeed", t)
				local period = (be.cd or 0.5) / (1 + as)
				table.insert(
					pending,
					{ at = t + 0.05, coeff = c, hits = nh, slot = "basic", kind = "direct" }
				)
				local over = buffGet("overcharge", t)
				if over then
					local on = math.min(over.max, nh)
					local per = areaAt(over.radius, crowd)
					table.insert(pending, {
						at = t + 0.1,
						coeff = over.value * on * per / math.max(1, on),
						hits = per,
						slot = "skill",
						kind = "end",
					})
				end
				log.basic += 1
				busyUntil = t + period
			end
		end
		t += dt
	end
	return { total = total, time = seconds, log = log }
end

---------------------------------------------------------------------------
-- loadouts
---------------------------------------------------------------------------

local function combos(list: { any }, k: number): { { any } }
	local out = {}
	local cur = {}
	local function rec(i: number)
		if #cur == k then
			table.insert(out, table.clone(cur))
			return
		end
		for j = i, #list do
			table.insert(cur, list[j])
			rec(j + 1)
			table.remove(cur)
		end
	end
	rec(1)
	return out
end

-- every legal loadout of the path at the level, with each skill's mod pick (rank 3+: both tried, the better kept)
function Sim.loadouts(Config: any, hero: any): { { any } }
	local skills = Sim.rows(Config, hero.set)
	local slots = AbilityRules.skillSlots(Config, hero.level)
	local out = {}
	for _, c in combos(skills, math.min(slots, #skills)) do
		local ids = {}
		for _, r in c do
			table.insert(ids, r.id)
		end
		if AbilityRules.loadoutPoints(Config, ids) <= Config.Abilities.loadoutCap then
			table.insert(out, c)
		end
	end
	return out
end

local function withMods(Config: any, hero: any, rows: { any }, crowd: boolean): { any }
	local out = {}
	for _, r in rows do
		local best, bestW = nil, -1
		local picks = if hero.skillRank >= 3 and r.mods then { 1, 2 } else { 0 }
		for _, m in picks do
			local eff = effOf(Config, hero, r, if m > 0 then m else nil)
			local o = Sim.outcome(Config, eff, crowd)
			local w = 0
			for _, e in o.events do
				w += e.coeff
			end
			for _, b in o.buffs do
				w += b.value * b.dur
			end
			w /= math.max(0.5, eff.cd) / o.uses
			if w > bestW then
				best, bestW = eff, w
			end
		end
		table.insert(out, { row = r, eff = best })
	end
	return out
end

local function superOf(Config: any, hero: any, crowd: boolean): any?
	if not AbilityRules.superUnlocked(Config, hero.level) then
		return nil
	end
	local _, super = Sim.rows(Config, hero.set)
	if not super then
		return nil
	end
	local best, bestW = nil, -1
	for _, m in (if hero.superRank >= 2 and super.mods then { 1, 2 } else { 0 }) do
		local eff = effOf(Config, hero, super, if m > 0 then m else nil)
		local o = Sim.outcome(Config, eff, crowd)
		local w = 0
		for _, e in o.events do
			w += e.coeff
		end
		w /= eff.cd
		if w > bestW then
			best, bestW = eff, w
		end
	end
	return { row = super, eff = best }
end

-- (polish pass 24) for the PvP sim (tests/pvp_sim.luau): a loadout's rows with their better mods, the super
Sim.withMods = withMods
Sim.superOf = superOf

-- The best loadout's damage for a fight kind: (damage a second, the loadout's ids)
function Sim.bestDamage(
	Config: any,
	hero: any,
	crowd: boolean,
	seconds: number?,
	noSuper: boolean?
): (number, { string }, any)
	local _, _, basicRow = Sim.rows(Config, hero.set)
	local super = if noSuper then nil else superOf(Config, hero, crowd)
	local best, bestIds, bestLog = -1, {}, nil
	for _, rows in Sim.loadouts(Config, hero) do
		local lo = withMods(Config, hero, rows, crowd)
		local r = Sim.fight(Config, hero, lo, super, basicRow, { crowd = crowd, seconds = seconds or 60 })
		if r.total > best then
			best = r.total
			bestIds = {}
			for _, x in rows do
				table.insert(bestIds, x.id)
			end
			bestLog = r.log
		end
	end
	return best / (seconds or 60), bestIds, bestLog
end

---------------------------------------------------------------------------
-- survivability and mobility
---------------------------------------------------------------------------

-- One skill's defence over a minute: { hp (shields and heals in max-health shares), cut (damage-taken share removed,
-- uptime-weighted) }
-- (polish pass 46) `window`: the seconds the fight lasts (default a minute; a squad's few seconds count each skill
-- about once)
function Sim.defence(Config: any, hero: any, eff: any, window: number?): (number, number)
	local W = window or 60
	local cd = Formulas.cooldown(Config, eff.cd, hero.focus, hero.classId)
	local uses = (W / cd + 1) * (1 + (if eff.recast then 1 else 0) + (eff.recasts or 0))
	local dur = eff.duration or 0
	local up = math.min(1, dur * uses / W)
	local hp, cut = 0, 0
	local evade = 0
	local b = eff.buff
	if b == "shield" then
		hp += (eff.value or 0) * uses
	elseif b == "mitigation" then
		cut += (eff.value or 0) * up
	elseif b == "resist" then
		cut += math.min(1, eff.value or 0) * up
	elseif b == "ironhide" then
		cut += math.min(0.5, eff.value or 0) * up * 0.8 -- part of what it takes comes back as shield
	elseif b == "regen" then
		hp += (eff.value or 0) * dur * uses
	elseif b == "parry" then
		cut += math.min(1, (eff.duration or 1) * uses / W)
	elseif b == "harvest" then
		hp += (eff.value or 0) * math.min(eff.harvestMax or 5, 3) * uses
	elseif b == "kinetic" then
		-- (the sink's resist is in its extra)
		cut += 0
	elseif b == "guise" then
		cut += math.min(1, dur * uses / W) * 0.5 -- robots take the hero for one of theirs
	end
	if eff.extra then
		for _, x in eff.extra do
			local xd = eff.formDur or dur
			local xup = math.min(1, xd * uses / W)
			if x[1] == "mitigation" or x[1] == "evade" then
				cut += x[2] * xup
			elseif x[1] == "resist" then
				cut += math.min(1, x[2]) * xup
			elseif x[1] == "bark" then
				cut += math.min(0.6, x[2]) * xup
			end
		end
	end
	if eff.heal then
		hp += eff.heal * uses
	end
	if eff.selfShield then
		hp += eff.selfShield * uses
	end
	if eff.allyHeal then
		local ticks = math.floor(dur / (eff.tick or 1) + 0.5)
		hp += eff.allyHeal * ticks * uses
	end
	-- a field that guards the heroes inside, its caster too (Sandstorm hides, Sanctuary, Blizzard Dome's resist)
	if eff.allyBuff == "resist" then
		cut += math.min(1, eff.allyBuffValue or 1) * up * 0.8
	elseif eff.allyBuff == "hidden" then
		evade += 0.7 * up
	end
	if eff.allyResist then
		cut += eff.allyResist * up
	end
	if eff.harvestShield then
		hp += eff.harvestShield * uses
	end
	if eff.rewindHeal then
		hp += eff.rewindHeal * uses
	end
	if eff.drain then
		hp += (eff.drainCap or 0.04) * (eff.channel or 1) * 0.5 * uses
	end
	-- out of sight: stealth and decoys (robots look again soon, and shots in flight still land), at most `EVADE`
	if eff.selfBuff == "resist" or eff.selfBuff == "hidden" then
		local sv = if eff.selfBuff == "resist" then math.min(1, eff.selfValue or 1) else 0.7
		evade += sv * math.min(1, (eff.selfDur or 0.5) * uses / W)
	end
	if eff.decoy then
		evade += 0.5 * math.min(1, eff.decoy * uses / W)
	end
	cut += math.min(Sim.EVADE, evade)
	-- stuns, roots and freezes on what attacks the hero (half: bosses resist and robots far away still shoot)
	local stop = 0
	for _, pair in
		{
			{ eff.status, eff.statusDur },
			{ eff.status2, eff.status2Dur },
			{ eff.endStatus, eff.endStatusDur },
		}
	do
		local s, d = pair[1], pair[2]
		if
			(s == "stun" or s == "freeze" or s == "float" or s == "toy" or s == "fear" or s == "knockup")
			and d
		then
			stop += d
		end
	end
	if stop > 0 and (eff.coeff or 0) >= 0 then
		cut += math.min(0.3, stop * uses / W * 0.5)
	end
	return hp, cut
end

-- Effective health (in the hero's max health) over a minute of incoming damage with the loadout that keeps the
-- hero up longest; (ehp in hit points, the loadout)
function Sim.survival(Config: any, hero: any, window: number?): (number, { string })
	local passive = hero.class.passive
	local base = 1
	if passive.id == "StandFirm" then
		base *= 1 - passive.mitigation
	end
	local skills = Sim.rows(Config, hero.set)
	local scored = {}
	for _, r in skills do
		local eff = effOf(Config, hero, r, if hero.skillRank >= 3 and r.mods then 1 else nil)
		local eff2 = if hero.skillRank >= 3 and r.mods then effOf(Config, hero, r, 2) else nil
		local hp, cut = Sim.defence(Config, hero, eff, window)
		if eff2 then
			local hp2, cut2 = Sim.defence(Config, hero, eff2, window)
			if hp2 + cut2 * 2 > hp + cut * 2 then
				hp, cut = hp2, cut2
			end
		end
		-- the Shapeshifter's Adapt after a change of form
		if passive.id == "Adapt" and (eff.form or eff.adapt or eff.guise or eff.skin) then
			local cd = Formulas.cooldown(Config, eff.cd, hero.focus, hero.classId)
			cut += passive.mitigation * math.min(
				1,
				passive.duration * ((window or 60) / cd + 1) / (window or 60)
			)
		end
		table.insert(scored, { row = r, hp = hp, cut = cut })
	end
	local slots = AbilityRules.skillSlots(Config, hero.level)
	local best, bestIds = 0, {}
	for _, c in combos(scored, math.min(slots, #scored)) do
		local ids, pts = {}, 0
		local hp, keep = 1, base
		for _, s in c do
			table.insert(ids, s.row.id)
			pts += s.row.pts
			hp += s.hp
			keep *= 1 - math.min(0.9, s.cut)
		end
		if pts <= Config.Abilities.loadoutCap then
			local sup = superOf(Config, hero, false)
			if sup then
				local shp, scut = Sim.defence(Config, hero, sup.eff, window)
				hp += shp
				keep *= 1 - math.min(0.9, scut)
			end
			-- windows overlap one another and the hits that matter: at most KEEP_FLOOR of the damage is ever cut
			local ehp = hp / math.max(Sim.KEEP_FLOOR, keep)
			if ehp > best then
				best, bestIds = ehp, ids
			end
		end
	end
	return best * hero.maxHealth, bestIds
end

-- Studs a second the path's travel moves cover over a minute (each used off cooldown), plus the archetype's
-- run speed (the mobility pick is anyone's)
function Sim.mobility(Config: any, hero: any): number
	local skills = Sim.rows(Config, hero.set)
	local studs = {}
	for _, r in skills do
		local eff = effOf(Config, hero, r, if hero.skillRank >= 3 and r.mods then 1 else nil)
		local d = Sim.travel(eff)
		if d > 0 then
			local cd = Formulas.cooldown(Config, eff.cd, hero.focus, hero.classId)
			table.insert(studs, d / cd)
		end
	end
	table.sort(studs, function(a, b)
		return a > b
	end)
	-- the two best travel moves count (a loadout carries one or two)
	return (studs[1] or 0) + (studs[2] or 0) * 0.5
end

-- Control: weighted crowd-control seconds a minute on the squad (stun 1, root 0.8, ... slow 0.25: CC_WEIGHT) with
-- the loadout that holds robots the longest; each skill used off cooldown
function Sim.control(Config: any, hero: any): (number, { string })
	local skills = Sim.rows(Config, hero.set)
	local scored = {}
	for _, r in skills do
		local best = 0
		for _, m in (if hero.skillRank >= 3 and r.mods then { 1, 2 } else { 0 }) do
			local eff = effOf(Config, hero, r, if m > 0 then m else nil)
			local o = Sim.outcome(Config, eff, true)
			local cd = Formulas.cooldown(Config, eff.cd, hero.focus, hero.classId) / o.uses
			best = math.max(best, o.cc * 60 / cd)
		end
		table.insert(scored, { row = r, cc = best })
	end
	local slots = AbilityRules.skillSlots(Config, hero.level)
	local top, ids = 0, {}
	for _, c in combos(scored, math.min(slots, #scored)) do
		local sum, pts, list = 0, 0, {}
		for _, x in c do
			sum += x.cc
			pts += x.row.pts
			table.insert(list, x.row.id)
		end
		if pts <= Config.Abilities.loadoutCap and sum > top then
			top, ids = sum, list
		end
	end
	return top * (1 + (hero.class.ccBonus or 0)), ids
end

-- A super's one cast: (single-target coefficient total, crowd coefficient total) at the hero's super rank
function Sim.superHit(Config: any, hero: any): (number, number)
	local _, super = Sim.rows(Config, hero.set)
	if not super then
		return 0, 0
	end
	local eff = effOf(Config, hero, super, nil)
	local a, b = 0, 0
	for _, e in Sim.outcome(Config, eff, false).events do
		a += e.coeff
	end
	for _, e in Sim.outcome(Config, eff, true).events do
		b += e.coeff
	end
	return a, b
end

function Sim.superValue(Config: any, hero: any, crowd: boolean, dps: number): number
	local _, super = Sim.rows(Config, hero.set)
	if not super then
		return 0
	end
	local best = 0
	for _, m in (if hero.superRank >= 2 and super.mods then { 1, 2 } else { 0 }) do
		local eff = effOf(Config, hero, super, if m > 0 then m else nil)
		local o = Sim.outcome(Config, eff, crowd)
		local coeff = 0
		for _, e in o.events do
			coeff += e.coeff
		end
		local v = hero.power
			* coeff
			* hero.class.damageMult
			* hero.critMult
			* (Config.Combat.powerDamage.super or 1)
		for _, b in o.buffs do
			local k = if b.kind == "power" then 1 elseif b.kind == "attackSpeed" then 0.5 else 0
			v += b.value * k * math.min(b.dur, 30) * dps
		end
		-- a cooldown cut counts as more of it (Quick Charge: x0.85)
		v *= super.cd / eff.cd
		best = math.max(best, v)
	end
	return best
end

-- Borrowing (crossLevel): the path's best single-target loadout with one of its skills swapped for a skill from
-- another archetype's path; the `top` strongest foreign skills (by damage a cooldown) are tried in every slot.
-- Returns (best ratio over the path's own best, that skill's id)
function Sim.borrow(Config: any, set: string, level: number, top: number?): (number, string?)
	local hero = Sim.hero(Config, set, level)
	local base, ids = Sim.bestDamage(Config, hero, false)
	local _, _, basicRow = Sim.rows(Config, set)
	local super = superOf(Config, hero, false)
	local own = {}
	for _, id in ids do
		own[id] = true
	end
	local foreign = {}
	for _, other in Config.Abilities.sets do
		if AbilityRules.archetypeOf(Config, other) ~= hero.classId then
			for _, r in (Sim.rows(Config, other)) do
				local eff = effOf(Config, hero, r, if hero.skillRank >= 3 and r.mods then 1 else nil)
				local o = Sim.outcome(Config, eff, false)
				local w = 0
				for _, e in o.events do
					w += e.coeff
				end
				for _, b in o.buffs do
					w += b.value * b.dur * 2
				end
				table.insert(foreign, { row = r, w = w / math.max(1, eff.cd) * o.uses })
			end
		end
	end
	table.sort(foreign, function(a, b)
		return a.w > b.w
	end)
	local bestRatio, bestId = 1, nil
	for k = 1, math.min(top or 20, #foreign) do
		local x = foreign[k].row
		for i = 1, #ids do
			local rows = {}
			local pts = 0
			for j, id in ids do
				local r = if j == i then x else Config.Abilities.list[id]
				table.insert(rows, r)
				pts += r.pts
			end
			if pts <= Config.Abilities.loadoutCap then
				local lo = withMods(Config, hero, rows, false)
				local r = Sim.fight(Config, hero, lo, super, basicRow, { seconds = 60 })
				local ratio = r.total / 60 / base
				if ratio > bestRatio then
					bestRatio, bestId = ratio, x.id
				end
			end
		end
	end
	return bestRatio, bestId
end

-- One skill's damage rate at a level's ranks: coefficient a second of its cooldown (its recasts counted), single
-- target and in the crowd, the better mod; what a borrowed skill brings to any loadout
function Sim.skillRate(Config: any, hero: any, row: any): (number, number)
	local bs, bc = 0, 0
	for _, m in (if hero.skillRank >= 3 and row.mods then { 1, 2 } else { 0 }) do
		local eff = effOf(Config, hero, row, if m > 0 then m else nil)
		local cd = Formulas.cooldown(Config, eff.cd, hero.focus, hero.classId)
		for k, crowd in { false, true } do
			local o = Sim.outcome(Config, eff, crowd)
			local w = 0
			for _, e in o.events do
				w += e.coeff
			end
			local rate = w * o.uses / math.max(cd, o.busy)
			if k == 1 then
				bs = math.max(bs, rate)
			else
				bc = math.max(bc, rate)
			end
		end
	end
	return bs, bc
end

---------------------------------------------------------------------------
-- weapons (polish pass 14, 2026-11-24): every weapon's kit on the same hero
---------------------------------------------------------------------------

-- A weapon pairs with any power, so every weapon is measured on one neutral hero: a Powerhouse (no damage passive)
-- at the level with typical gear. The kit is the weapon's own M1 and its open Z X C V (all four once Mastery opens
-- them; `keys` limits it, e.g. 1 for a new weapon's Z only), ranked like skills (Sim.hero's skillRank). Weapon
-- moves keep their own numbers (no Combat.powerDamage) and no super is cast (the super is the path's).
Sim.WEAPON_SET = "Titan"

-- (the four skill rows Z X C V in key order, the M1 row)
function Sim.weaponRows(Config: any, id: number): ({ any }, any)
	local A = Config.Abilities.list
	local skills = {}
	for _, key in Config.Weapons.keys do
		local r = A["W" .. id .. key]
		if r then
			table.insert(skills, r)
		end
	end
	return skills, A["W" .. id .. "M1"]
end

function Sim.weaponHero(Config: any, level: number): any
	return Sim.hero(Config, Sim.WEAPON_SET, level)
end

-- One weapon at a level: { single, crowd (damage a second), ehp (effective health in max-health shares, with its
-- mitigation, resist, shields, heals and stuns on the attacker, all four moves carried), allyCut (the share of
-- damage its ally cover takes off friends over a minute), control, byKey (each move's own rate: single, crowd) }
function Sim.weaponMeasure(Config: any, id: number, level: number, keys: number?): any
	local hero = Sim.weaponHero(Config, level)
	local skills, basic = Sim.weaponRows(Config, id)
	local open = {}
	for i = 1, math.min(keys or 4, #skills) do
		table.insert(open, skills[i])
	end
	local out = { id = id, level = level, byKey = {} }
	for k, crowd in { false, true } do
		local lo = withMods(Config, hero, open, crowd)
		local r = Sim.fight(Config, hero, lo, nil, basic, { crowd = crowd, seconds = 60, weapon = true })
		if k == 1 then
			out.single = r.total / 60
			out.log = r.log
		else
			out.crowd = r.total / 60
			out.crowdLog = r.log
		end
	end
	-- the M1 alone (what the weapon does between its moves)
	local bs = Sim.fight(Config, hero, {}, nil, basic, { seconds = 30, weapon = true })
	local bc = Sim.fight(Config, hero, {}, nil, basic, { crowd = true, seconds = 30, weapon = true })
	out.basicSingle, out.basicCrowd = bs.total / 30, bc.total / 30
	-- defence: every carried move off cooldown (the weapon's four keys are all on its bar)
	local hp, keep, allyCut, cc = 1, 1, 0, 0
	for _, r in open do
		local best, bestHp, bestCut = nil, 0, 0
		for _, m in (if hero.skillRank >= 3 and r.mods then { 1, 2 } else { 0 }) do
			local eff = effOf(Config, hero, r, if m > 0 then m else nil)
			local h, c = Sim.defence(Config, hero, eff)
			if not best or h + c * 2 > bestHp + bestCut * 2 then
				best, bestHp, bestCut = eff, h, c
			end
		end
		if best and best.allies and (best.buff == "resist" or best.buff == "mitigation") then
			-- cover for friends nearby (Tower Shield's Cover Allies): what it takes off them, the caster's own share
			-- counted in ehp as usual
			local cd = Formulas.cooldown(Config, best.cd, hero.focus, hero.classId)
			local up = math.min(1, (best.duration or 0) * (60 / cd + 1) / 60)
			allyCut += math.min(1, best.value or 0) * up
		end
		hp += bestHp
		keep *= 1 - math.min(0.9, bestCut)
		local o = Sim.outcome(Config, best, true)
		local cd = Formulas.cooldown(Config, best.cd, hero.focus, hero.classId) / o.uses
		cc += o.cc * 60 / cd
	end
	out.ehp = hp / math.max(Sim.KEEP_FLOOR, keep)
	out.allyCut = allyCut
	out.control = cc
	-- each move's own rate (the coefficient a second of its cooldown, single and crowd)
	for _, r in skills do
		local s, c = Sim.skillRate(Config, hero, r)
		out.byKey[r.weaponKey] = { single = s, crowd = c, row = r }
	end
	return out
end

-- every weapon at every level: { [level] = { [id] = metrics } }
function Sim.weaponTable(Config: any, levels: { number }?, keys: number?): any
	local out = {}
	for _, level in levels or Sim.LEVELS do
		out[level] = {}
		for _, id in Config.Weapons.playable do
			if Config.Abilities.list["W" .. id .. "M1"] then
				out[level][id] = Sim.weaponMeasure(Config, id, level, keys)
			end
		end
	end
	return out
end

-- sold for Robux (Config.Weapons.list source "robux:...")
function Sim.weaponSold(Config: any, id: number): boolean
	for _, w in Config.Weapons.list do
		if w[1] == id then
			return string.sub(w[6], 1, 6) == "robux:"
		end
	end
	return false
end

---------------------------------------------------------------------------
-- the table
---------------------------------------------------------------------------

function Sim.bossTtk(Config: any, hero: any, single: number, set: string): { [string]: number }
	local out = {}
	local skills = Sim.rows(Config, set)
	local melee = 0
	for _, r in skills do
		if r.shape == "arc" or (r.range or 99) <= 16 then
			melee += 1
		end
	end
	local _, _, basic = Sim.rows(Config, set)
	local isMelee = basic.shape == "arc" or (basic.range or 99) <= 28 or melee >= 3
	for _, b in Sim.BOSSES do
		local e = Config.Enemies[b.enemy]
		local hp = Formulas.enemyHealth(Config, b.enemy, hero.level) * Sim.BOSS_HP_MULT
		local up = if isMelee then b.meleeUptime else b.rangedUptime
		out[b.id] = hp / (single * up * (1 - (e.mitigation or 0)))
	end
	return out
end

function Sim.measure(Config: any, set: string, level: number): any
	local hero = Sim.hero(Config, set, level)
	local single, singleIds = Sim.bestDamage(Config, hero, false)
	local crowd, crowdIds = Sim.bestDamage(Config, hero, true)
	local ehp, ehpIds = Sim.survival(Config, hero)
	local control, controlIds = Sim.control(Config, hero)
	-- one super cast's worth in hit points: its hits (x the super's damage multiplier) plus its damage buffs over the
	-- fight's own damage a second (power at its value, attack speed at half: skills get half of it)
	local superSingle, superCrowd = 0, 0
	if AbilityRules.superUnlocked(Config, level) then
		superSingle = Sim.superValue(Config, hero, false, single)
		superCrowd = Sim.superValue(Config, hero, true, crowd)
	end
	return {
		control = control,
		controlIds = controlIds,
		superSingle = superSingle,
		superCrowd = superCrowd,
		set = set,
		classId = hero.classId,
		level = level,
		single = single,
		crowd = crowd,
		ehp = ehp,
		mobility = Sim.mobility(Config, hero),
		ttk = Sim.bossTtk(Config, hero, single, set),
		singleIds = singleIds,
		crowdIds = crowdIds,
		ehpIds = ehpIds,
	}
end

-- every path at every level: { [level] = { [set] = metrics } }
function Sim.table(Config: any, levels: { number }?): any
	local out = {}
	for _, level in levels or Sim.LEVELS do
		out[level] = {}
		for _, set in Config.Abilities.sets do
			out[level][set] = Sim.measure(Config, set, level)
		end
	end
	return out
end

-- (polish pass 20) the typical hero at a level: the median single-target damage a second and max health over every
-- power path, typical gear and build (cached). The world bosses' health curve (Config.Boss.hp.curve) is this damage
-- against level 20's; the boss fight sims (polish pass 20 #0, the boss counters, bosses-3, the boss fights pass) hit
-- with it.
local typicalCache: { [number]: { number } } = {}
function Sim.typical(Config: any, level: number): (number, number)
	local c = typicalCache[level]
	if not c then
		local dps, hp = {}, {}
		for _, set in Config.Abilities.sets do
			local hero = Sim.hero(Config, set, level)
			table.insert(dps, (Sim.bestDamage(Config, hero, false)))
			table.insert(hp, hero.maxHealth)
		end
		c = { Sim.median(dps), Sim.median(hp) }
		typicalCache[level] = c
	end
	return c[1], c[2]
end

function Sim.median(list: { number }): number
	local s = table.clone(list)
	table.sort(s)
	local n = #s
	if n == 0 then
		return 0
	end
	if n % 2 == 1 then
		return s[(n + 1) // 2]
	end
	return (s[n // 2] + s[n // 2 + 1]) / 2
end

return Sim
