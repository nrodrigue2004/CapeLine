--!strict
-- RageRules: the Rage Legendary perk (nate approved 2026-11-21 03:08Z; Everything Left 800: "A rage passive: hits
-- taken build damage"). Damage the hero takes fills a 0-100 meter (Config.Gear.perks.Rage.perPct a 1% of max
-- health); the meter adds up to `bonus` damage (linear, capped at full); it holds `hold` s after the last hit taken
-- or the last cast, then drains `decay` points a second. PvP: the bonus counts at PvpRules.perk's share (half).
-- PerkService runs it on the server (the only copy that counts); the HUD and the aura read the Rage attribute.
-- Pure: no Roblox types, so Lune tests it.

local RageRules = {}

export type Meter = { value: number, at: number, activeAt: number }

local function row(config: any): any
	return config.Gear.perks.Rage
end

function RageRules.new(): Meter
	return { value = 0, at = 0, activeAt = -math.huge }
end

-- Bring the meter up to `now`: it drains only after `hold` s with no hit taken and no cast (activeAt)
function RageRules.step(config: any, m: Meter, now: number, activeAt: number?): number
	local r = row(config)
	if activeAt and activeAt > m.activeAt then
		m.activeAt = activeAt
	end
	local from = math.max(m.at, m.activeAt + r.hold)
	if now > from and m.value > 0 then
		m.value = math.max(0, m.value - (now - from) * r.decay)
	end
	m.at = math.max(m.at, now)
	return m.value
end

-- A hit taken: `fraction` of max health (after mitigation and shields). Returns the new value and whether this
-- hit filled it (the juice moment)
function RageRules.hurt(config: any, m: Meter, fraction: number, now: number): (number, boolean)
	local r = row(config)
	RageRules.step(config, m, now, now)
	if fraction <= 0 then
		return m.value, false
	end
	local was = m.value
	m.value = math.min(r.max, m.value + fraction * 100 * r.perPct)
	return m.value, RageRules.isFull(config, m.value) and not RageRules.isFull(config, was)
end

function RageRules.share(config: any, value: number): number
	return math.clamp(value / row(config).max, 0, 1)
end

function RageRules.isFull(config: any, value: number): boolean
	return RageRules.share(config, value) >= row(config).full
end

-- The damage multiplier for a hit dealt with this much rage. pvpShare: PvpRules.perk(config, "Rage") on a PvP
-- hit (0.5), else 1
function RageRules.mult(config: any, value: number, pvpShare: number?): number
	return 1 + row(config).bonus * RageRules.share(config, value) * (pvpShare or 1)
end

-- The Rage attribute: the value rounded down to `step` points (0 when the hero has no Rage perk), so a drain sends
-- at most max / step changes
function RageRules.shown(config: any, value: number): number
	local r = row(config)
	if RageRules.isFull(config, value) then
		return r.max
	end
	return math.floor(math.max(0, value) / r.step) * r.step
end

-- The HUD's line: "RAGE +12%" and "FULL RAGE +25%"
function RageRules.label(config: any, shown: number): string
	local pct = math.floor(row(config).bonus * RageRules.share(config, shown) * 100 + 0.5)
	if RageRules.isFull(config, shown) then
		return string.format("FULL RAGE +%d%%", pct)
	end
	return string.format("RAGE +%d%%", pct)
end

return RageRules
