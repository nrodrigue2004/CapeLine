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

-- (polish pass 41) the meter fills from a real fight: a hit or kill counts only while the hero has landed a hit on a
-- robot, a boss's body or objective, an incident's object or a flagged player in the last `fightWindow` s (`lastAt`:
-- the last such hit). Training dummies that never fall, the HQ boss sim and Mirror Double copies fill nothing (an
-- idle hero at the HQ dummies filled a meter in about 10 s, so the Awaken badges came from mashing M1).
function Awakening.fighting(config: any, lastAt: number?, now: number): boolean
	return lastAt ~= nil and now - lastAt <= (config.Abilities.awakening.fightWindow or math.huge)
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

-- (polish pass 41) an Awakened super's hit on a player: Awakening's power is halved in PvP (pvpDamage 0.10 against
-- damage 0.20), but the super's own +30% (superCoeff, Awakening.boostSuper) went through in full, so an Awakened super
-- took 1.43x a plain one off a flagged hero. This is the factor that leaves PvP the same share of superCoeff as of
-- the damage boost: (1 + superCoeff x pvpDamage / damage) / (1 + superCoeff), 1.15 / 1.30 today.
function Awakening.pvpSuper(config: any): number
	local aw = config.Abilities.awakening
	local share = if aw.damage > 0 then aw.pvpDamage / aw.damage else 1
	return (1 + aw.superCoeff * share) / (1 + aw.superCoeff)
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

-- (polish pass 18) the families' key for two paths: the two family ids in familyOrder order, joined by "+"
function Awakening.familyKey(config: any, a: string, b: string): string?
	local cfg = config.Abilities.combos
	local fa, fb = cfg.familyOf[a], cfg.familyOf[b]
	if not fa or not fb then
		return nil
	end
	local ia, ib = table.find(cfg.familyOrder, fa) or 0, table.find(cfg.familyOrder, fb) or 0
	if ia > ib then
		fa, fb = fb, fa
	end
	return fa .. "+" .. fb
end

-- (polish pass 18) the combo two supers' paths make: the named pair (the specials) first, then two of the same path
-- (`same`), else their families' row. Order of the two never matters. nil only for a path in no family.
function Awakening.comboFor(config: any, a: string, b: string): any
	local p = pairOf(config, a, b)
	if p then
		return p
	end
	local cfg = config.Abilities.combos
	if a == b and cfg.familyOf[a] then
		return cfg.same
	end
	local key = Awakening.familyKey(config, a, b)
	return key and cfg.families[key] or nil
end

-- (polish pass 18) every combo row in one numbered list (the record's r.x): the named pairs as they were (1-10, so
-- old indices hold), then `same`, then the families in familyOrder order. Built once per Config table.
local rowsCache: { [any]: { any } } = {}
function Awakening.comboRows(config: any): { any }
	local cfg = config.Abilities.combos
	local cached = rowsCache[cfg]
	if cached then
		return cached
	end
	local rows: { any } = {}
	for _, p in cfg.pairs do
		table.insert(rows, p)
	end
	table.insert(rows, cfg.same)
	local order = cfg.familyOrder
	for i = 1, #order do
		for j = i, #order do
			local row = cfg.families[order[i] .. "+" .. order[j]]
			if row then
				table.insert(rows, row)
			end
		end
	end
	rowsCache[cfg] = rows
	return rows
end

function Awakening.comboIndex(config: any, row: any): number?
	return table.find(Awakening.comboRows(config), row)
end

function Awakening.comboRow(config: any, index: number?): any
	return if index then Awakening.comboRows(config)[index] else nil
end

-- (polish pass 18) the path whose look draws a combo ("self": the caster's own)
function Awakening.comboLook(row: any, set: string?): string?
	if row.look == "self" then
		return set
	end
	return row.look
end

-- (polish pass 18) the combo window's pay: x reward.mult on a street-work reward finished before `untilT`, else 1
function Awakening.comboPay(config: any, action: string, untilT: number?, now: number): number
	local rw = config.Abilities.combos.reward
	if untilT and now < untilT and rw.actions[action] then
		return rw.mult
	end
	return 1
end

-- (polish pass 18) the one-time Renown bonus for a combo at this hero level (before the rookie boost)
function Awakening.comboRenown(config: any, level: number): number
	local r = config.Abilities.combos.reward.renown
	return math.floor((r[1] + r[2] * math.max(1, level)) * config.Economy.scale.renown + 0.5)
end

-- (polish pass 18) may this player take one more combo Renown bonus now? `ledger`: their bonus times; at most
-- reward.perHour in any reward.hour. A yes is written into the ledger.
function Awakening.comboRenownOk(config: any, ledger: { number }, now: number): boolean
	local rw = config.Abilities.combos.reward
	local i = 1
	while i <= #ledger do
		if now - ledger[i] >= rw.hour then
			table.remove(ledger, i)
		else
			i += 1
		end
	end
	if #ledger >= rw.perHour then
		return false
	end
	table.insert(ledger, now)
	return true
end

-- (polish pass 41) is a real foe (`isFoe`: a robot, a boss's part, a site's object, a flagged player) within a super's
-- reach (combos.foeReach, the longest super's range) of where the two supers were cast? A combo with none pays nothing (its blast and look
-- still play): two friends trading supers in a safehouse or at the HQ dummies made 6 combos in about 9 minutes, each
-- with its Renown bonus and the x1.25 window.
function Awakening.foeNear(
	config: any,
	x: number,
	y: number,
	z: number,
	list: { any },
	isFoe: (any) -> boolean
): boolean
	local cfg = config.Abilities.combos
	local d = cfg.foeReach or cfg.distance
	for _, c in list do
		local dx, dy, dz = c.x - x, c.y - y, c.z - z
		if dx * dx + dy * dy + dz * dz <= d * d and isFoe(c) then
			return true
		end
	end
	return false
end

-- (after polish pass 41, Lane B 2026-11-27) would a combo at the hint's spot pay? The device's own reading of the
-- server's rule (Awakening.foeNear): not at the HQ, and a foe it can see within reach: a robot or the world boss
-- (`foes`: { x, y, z } points), or the hero is flagged for PvP (another flagged player may be the foe). The "COMBO!"
-- hint shows only then: two friends trading supers in a safehouse or at the HQ dummies saw it and were paid nothing.
function Awakening.hintPays(
	config: any,
	spot: { x: number, y: number, z: number }?,
	foes: { { x: number, y: number, z: number } },
	inHq: boolean,
	flagged: boolean
): boolean
	if inHq or not spot then
		return false
	end
	if flagged then
		return true
	end
	return Awakening.foeNear(config, spot.x, spot.y, spot.z, foes, function()
		return true
	end)
end

-- (polish pass 18) the device's hint: another hero's super at `open` (its time and where it landed) is still in the
-- window and within reach of `me`, and your own super is ready. Pure: the Hud's ring and chip read it.
function Awakening.comboHint(
	config: any,
	open: { t: number, x: number, y: number, z: number }?,
	now: number,
	me: { x: number, y: number, z: number }?,
	superReady: boolean
): boolean
	if not open or not me or not superReady then
		return false
	end
	local cfg = config.Abilities.combos
	if now - open.t > cfg.window or now < open.t - 0.5 then
		return false
	end
	local dx, dy, dz = open.x - me.x, open.y - me.y, open.z - me.z
	return dx * dx + dy * dy + dz * dz <= cfg.distance * cfg.distance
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
				local p = Awakening.comboFor(config, use.set, other.set)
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
