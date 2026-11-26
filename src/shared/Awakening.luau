--!strict
-- Awakening (nate, 2026-11-16): a meter fills from fighting; when full the hero can awaken for 15 s of
-- power (more damage, faster cooldowns, a stronger super, an aura). Same for every hero; nothing sold
-- touches it. Also the team-up combo check (spec: Social table, two supers within 3 s and 30 studs).

local Awakening = {}

export type Meter = { value: number, untilT: number }

function Awakening.new(): Meter
	return { value = 0, untilT = 0 }
end

function Awakening.active(m: Meter, now: number): boolean
	return now < m.untilT
end

-- kind: "basicHit", "skillHit", "superHit", "kill"; count = targets hit
function Awakening.gain(config: any, m: Meter, kind: string, count: number, now: number): number
	if Awakening.active(m, now) then
		return m.value -- the meter is spent while awake
	end
	local aw = config.Abilities.awakening
	local per = aw.gain[kind] or 0
	-- the first target counts in full, extra targets half (an AoE does not fill it in one cast)
	local amount = per * (1 + math.max(0, count - 1) * 0.5)
	m.value = math.min(aw.max, m.value + amount)
	return m.value
end

-- fraction of max health lost in one hit
function Awakening.hurt(config: any, m: Meter, fraction: number, now: number): number
	if Awakening.active(m, now) then
		return m.value
	end
	local aw = config.Abilities.awakening
	m.value = math.min(aw.max, m.value + fraction * 100 * aw.gain.hurtPerPct)
	return m.value
end

-- A flat amount (a perfect block's +10, H1); like gain, nothing while awake
function Awakening.add(config: any, m: Meter, amount: number, now: number): number
	if Awakening.active(m, now) then
		return m.value
	end
	m.value = math.min(config.Abilities.awakening.max, m.value + amount)
	return m.value
end

function Awakening.ready(config: any, m: Meter, now: number): boolean
	return m.value >= config.Abilities.awakening.max and not Awakening.active(m, now)
end

-- Spend a full meter. Returns true when it started.
function Awakening.start(config: any, m: Meter, now: number): boolean
	if not Awakening.ready(config, m, now) then
		return false
	end
	m.value = 0
	m.untilT = now + config.Abilities.awakening.duration
	return true
end

-- (polish pass 17) end an Awakening now (Downed, defeated, a slot switch): the rest of its time is gone. Returns true
-- when one was running. The meter's value is untouched (it was spent when it started).
function Awakening.stop(m: Meter, now: number): boolean
	local was = Awakening.active(m, now)
	m.untilT = 0
	return was
end

-- (polish pass 17) the seconds an Awakening starting now takes off a skill cooldown with `left` s to run: skill
-- cooldowns run cooldownRate times as fast while it lasts, so one due inside it comes `left - left / rate` sooner,
-- a longer one `duration x (rate - 1)` sooner. Supers are not sped (a super cast while awake has superCharge).
function Awakening.cooldownCut(config: any, left: number): number
	local aw = config.Abilities.awakening
	local rate = aw.cooldownRate or 1
	if left <= 0 or rate <= 1 then
		return 0
	end
	local span = aw.duration * rate
	if left <= span then
		return left - left / rate
	end
	return aw.duration * (rate - 1)
end

-- (polish pass 17) a super cast while Awakened: every damage number in `keys` (AbilityRules.SCALED) superCoeff
-- harder and the radius superRadius wider. The server and the casting device both call it, so the ring the device
-- draws (and the held aim) is the size that hits. `eff` is the cast's own copy; returns it.
function Awakening.boostSuper(config: any, eff: any, keys: { string }): any
	local aw = config.Abilities.awakening
	for _, k in keys do
		if type(eff[k]) == "number" then
			eff[k] *= 1 + aw.superCoeff
		end
	end
	if type(eff.radius) == "number" then
		eff.radius *= aw.superRadius or 1
	end
	eff.awakenedSuper = true
	return eff
end

-- (polish pass 17) the health a hit really took, for the meter: an overkill blow counts only what was left (a boss
-- slam on a low hero filled the whole meter)
function Awakening.hurtShare(amount: number, health: number, maxHealth: number): number
	return math.clamp(math.min(amount, math.max(0, health)) / math.max(1, maxHealth), 0, 1)
end

function Awakening.damageMult(config: any, m: Meter, now: number, pvp: boolean?): number
	if not Awakening.active(m, now) then
		return 1
	end
	local aw = config.Abilities.awakening
	return 1 + (if pvp then aw.pvpDamage else aw.damage)
end

---------------------------------------------------------------------------
-- Team-up combos
---------------------------------------------------------------------------

-- key: the caster's phase (EnemyService.soloKey: a private run's key, nil in the open world)
export type SuperUse = { hero: number, set: string, x: number, y: number, z: number, t: number, key: number? }
export type ComboBook = { recent: { SuperUse } }

function Awakening.comboBook(): ComboBook
	return { recent = {} }
end

local function pairOf(config: any, a: string, b: string): any
	for _, p in config.Abilities.combos.pairs do
		local s1, s2 = p.sets[1], p.sets[2]
		if (s1 == a and s2 == b) or (s1 == b and s2 == a) then
			return p
		end
	end
	return nil
end

-- Note a super. Returns the combo row and the partner's use when it completes a pair.
-- canPair(a, b): false between flagged PvP opponents (M8).
function Awakening.noteSuper(
	config: any,
	book: ComboBook,
	use: SuperUse,
	canPair: ((number, number) -> boolean)?
): (any, SuperUse?)
	local cfg = config.Abilities.combos
	local i = 1
	while i <= #book.recent do
		if use.t - book.recent[i].t > cfg.window then
			table.remove(book.recent, i)
		else
			i += 1
		end
	end
	for k, other in book.recent do
		-- (polish pass 17) never across phases: a private run's hero and an open-world hero at the same map site never
		-- see each other's robots or casts, so their supers never meet either
		if other.hero ~= use.hero and other.key == use.key then
			local dx, dy, dz = other.x - use.x, other.y - use.y, other.z - use.z
			if dx * dx + dy * dy + dz * dz <= cfg.distance * cfg.distance then
				local p = pairOf(config, use.set, other.set)
				if p and (not canPair or canPair(use.hero, other.hero)) then
					table.remove(book.recent, k) -- each super pairs once
					return p, other
				end
			end
		end
	end
	table.insert(book.recent, use)
	return nil, nil
end

return Awakening
