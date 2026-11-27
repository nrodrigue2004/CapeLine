-- The PvP time-to-kill sim (polish pass 24, 2026-11-26): two flagged heroes fighting one on one, over the same model
-- as the power path balance sim (tests/balance_sim.luau: the real Config.Abilities rows, AbilityRules.effective,
-- CastPlan's geometry, typical gear and ranks by level), with PvP's own rules from Shared.PvpRules and CombatService:
-- * the attacker's Power is PvpRules.power (the level baseline, gear Might compressed to +10% at most), its crits and
--   cooldowns from Precision and Focus at Pvp.minorScale; no Combat.powerDamage (that is powers on robots); supers at
--   Pvp.superMult; Awakening at Abilities.awakening.pvpDamage; borrowed skills at Abilities.crossDamage (Sim.fight)
-- * the target dies at PvpRules.health (the class baseline, Vitality compressed): CombatService scales each hit by
--   maxHealth / pvpHealth, so its real max health cancels out; its class passive mitigation counts (Stand Firm)
-- * the attacker opens with everything ready (the fight's first second is the opener) and keeps its best rotation
--   against a single target (Sim.fight with opts.hp: the time the target's health is gone)
-- Every number is a model of play, not the server: what it pins is how levels, gear, paths and supers compare in PvP.
-- Used by tests/polish_pass24_test.luau; BALANCE_REPORT=1 prints the tables.

local Sim = require("./balance_sim")
local PvpRules = require("../src/shared/PvpRules")
local Formulas = require("../src/shared/Formulas")
local GearMath = require("../src/shared/GearMath")
local AbilityRules = require("../src/shared/AbilityRules")
local Awakening = require("../src/shared/Awakening")

local P = {}

P.LEVELS = { 10, 15, 30, 40 } -- level 10 is PvP's first level (Pvp.minLevel)
P.MAX_TIME = 180

-- gear tiers by name: what the balance sim's typical build carries at a level, or the weakest and strongest kit
P.KITS = {
	low = { tier = "Common", up = 0 },
	top = { tier = "Legendary", up = 6 },
}

-- The PvP view of the config the fight model reads
function P.config(Config: any): any
	local C = table.clone(Config)
	C.Combat = table.clone(Config.Combat)
	-- PvP hits skip Combat.powerDamage (CombatService.rollDamage); supers deal Pvp.superMult (FlagService.damage)
	C.Combat.powerDamage = { super = Config.Pvp.superMult }
	C.Abilities = table.clone(Config.Abilities)
	C.Abilities.awakening = table.clone(Config.Abilities.awakening)
	C.Abilities.awakening.damage = Config.Abilities.awakening.pvpDamage
	-- (polish pass 41) an Awakened super's own boost at PvP's share too (Awakening.pvpSuper, CombatService.pvpHit)
	C.Abilities.awakening.superCoeff = (1 + Config.Abilities.awakening.superCoeff)
			* Awakening.pvpSuper(Config)
		- 1
	return C
end

-- Gear stats for a kit (Sim.gear's split, any tier)
function P.gear(Config: any, level: number, kit: { tier: string, up: number }): { [string]: number }
	local G = Config.Gear
	local stats = { Might = 0, Vitality = 0, Focus = 0, Precision = 0, Resolve = 0 }
	local spread = { "Might", "Focus", "Precision", "Vitality" }
	local mult = GearMath.upgradeMult(Config, kit.up)
	for _, slot in G.slotOrder do
		local main = G.slots[slot].main
		if main then
			local budget = GearMath.baseBudget(Config, slot, kit.tier, level) * mult
			local nb = G.tiers[kit.tier].bonus
			local mainPart = if nb > 0 then budget * G.budget.mainShare else budget
			stats[main] += mainPart
			for _, name in spread do
				stats[name] += (budget - mainPart) / #spread
			end
		end
	end
	return stats
end

-- A flagged hero of a path at a level (kit: P.KITS name, or the typical build). `vs`: the other hero's level, read by a
-- PvpRules.levels band when the config has one (the PvP stats of both heroes at their banded levels)
function P.hero(Config: any, set: string, level: number, kit: string?, vs: number?): any
	local h = Sim.hero(Config, set, level)
	if kit and P.KITS[kit] then
		h.gear = P.gear(Config, level, P.KITS[kit])
	end
	local g = h.gear
	local L = level
	if vs and (PvpRules :: any).levels then
		L = (PvpRules :: any).levels(Config, level, vs)
	end
	h.pvpLevel = L
	-- (nate's card 2026-11-26) a lower hero's ranks lifted to Pvp.rankLift's at its banded level. The server lifts
	-- only the hit's damage (coeff, mod, capstone); the model lifts the whole rank (rank 4's cooldown too), so it reads a
	-- little kinder to the lower hero than play
	if L > level and Config.Pvp.rankLift and (PvpRules :: any).liftRank then
		h.skillRank = math.max(h.skillRank, (PvpRules :: any).liftRank(Config, "skill", vs :: number))
		h.superRank = math.max(h.superRank, (PvpRules :: any).liftRank(Config, "super", vs :: number))
	end
	-- the fight's PvP damage scale (Pvp.damage, the higher hero's level) folded into Power: every hit carries it
	h.power = PvpRules.power(Config, L, g.Might) * PvpRules.damageScale(Config, math.max(level, vs or level))
	h.crit = Formulas.critChance(Config, PvpRules.minor(Config, g.Precision))
	h.critMult = 1 + h.crit * Config.Stats.precision.critBonus
	h.focus = PvpRules.minor(Config, g.Focus)
	h.pvpHealth = PvpRules.health(Config, L, g.Vitality, h.classId)
	local passive = h.class.passive
	h.mitigation = if passive.id == "StandFirm" then passive.mitigation else 0
	return h
end

-- The attacker's best single-target PvP loadout against a target of `hp` (the quickest kill), cached by key
local builds: { [string]: any } = {}
function P.build(C: any, hero: any, hp: number, key: string?): any
	local k = key or (hero.set .. ":" .. hero.level .. ":" .. tostring(hero.power))
	if builds[k] then
		return builds[k]
	end
	local _, _, basic = Sim.rows(C, hero.set)
	local super = Sim.superOf(C, hero, false)
	local best, bestLo = math.huge, nil
	for _, rows in Sim.loadouts(C, hero) do
		local lo = Sim.withMods(C, hero, rows, false)
		local r = Sim.fight(
			C,
			hero,
			lo,
			super,
			basic,
			{ seconds = P.MAX_TIME, hp = hp, hitCap = P.cap(C, hp), pvp = true }
		)
		local t = if r.total >= hp then r.time else P.MAX_TIME * hp / math.max(1, r.total)
		if t < best then
			best, bestLo = t, lo
		end
	end
	local b = { lo = bestLo, super = super, basic = basic }
	builds[k] = b
	return b
end

-- The most one PvP hit takes off a target of `hp` (Pvp.damage.hitCap), or nil
function P.cap(C: any, hp: number): number?
	local d = C.Pvp.damage
	return if d and d.hitCap then d.hitCap * hp else nil
end

-- Seconds for `att` to beat `tgt` (both from P.hero); C is P.config's view
function P.ttk(C: any, att: any, tgt: any, key: string?): number
	local hp = tgt.pvpHealth
	local b = P.build(C, att, hp, key)
	local r = Sim.fight(C, att, b.lo, b.super, b.basic, {
		seconds = P.MAX_TIME,
		hp = hp,
		mitigation = tgt.mitigation,
		hitCap = P.cap(C, hp),
		pvp = true,
	})
	return if r.total >= hp then r.time else P.MAX_TIME * hp / math.max(1, r.total)
end

-- The hardest single cast a hero has (a skill or the super, its hits inside 1.5 s, the better mod, charged, a crit,
-- awakened) as a share of a target's PvP health: 1 or more is a one-shot. Returns (share, ability id)
function P.burst(C: any, hero: any, tgtHp: number): (number, string?)
	local skills, super = Sim.rows(C, hero.set)
	local rows = table.clone(skills)
	if super and AbilityRules.superUnlocked(C, hero.level) then
		table.insert(rows, super)
	end
	local AW = C.Abilities.awakening
	local best, bestId = 0, nil
	for _, row in rows do
		local rank = if row.slot == "super" then hero.superRank else hero.skillRank
		local mods = if row.mods
				and ((row.slot == "super" and rank >= 2) or (row.slot ~= "super" and rank >= 3))
			then { 1, 2 }
			else { 0 }
		for _, m in mods do
			local eff = AbilityRules.effective(C, row.id, rank, if m > 0 then m else nil)
			local o = Sim.outcome(C, eff, false)
			local per = hero.class.damageMult * (1 + C.Stats.precision.critBonus) * (1 + AW.damage)
			if row.charge then
				per *= row.charge.mult
			end
			if row.slot == "super" then
				per *= (C.Combat.powerDamage.super or 1) * (1 + AW.superCoeff)
			end
			local cap = P.cap(C, tgtHp) or math.huge
			local d = 0
			for _, e in o.events do
				if e.t <= 1.5 + (eff.cast or 0) then
					d += math.min(cap, hero.power * e.coeff * per)
				end
			end
			local share = d / tgtHp
			if share > best then
				best, bestId = share, row.id
			end
		end
	end
	return best, bestId
end

-- Every path's TTK on a typical target of `tl` (the median PvP health of every path) from level `al`; returns
-- { [set] = seconds }, plus the median
function P.row(Config: any, al: number, tl: number, kit: string?): ({ [string]: number }, number)
	local C = P.config(Config)
	local hps = {}
	for _, set in Config.Abilities.sets do
		table.insert(hps, P.hero(Config, set, tl, nil, al).pvpHealth)
	end
	local tgt = { pvpHealth = Sim.median(hps), mitigation = 0 }
	local out, list = {}, {}
	for _, set in Config.Abilities.sets do
		local att = P.hero(Config, set, al, kit, tl)
		local t = P.ttk(
			C,
			att,
			tgt,
			set .. ":" .. al .. ":" .. tl .. ":" .. tostring(kit) .. ":" .. tostring(C.Pvp)
		)
		out[set] = t
		table.insert(list, t)
	end
	return out, Sim.median(list)
end

return P
