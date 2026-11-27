--!strict
-- ShiftRules: the Shapeshifter's rules as plain maths (nate 2026-11-21: the 5th class, "kinda like ant man + beast
-- boy"), so Lune tests what the server does (HeroService, CombatService).
-- * adapt: the Adapt passive (Classes.Shapeshifter.passive): every change of form, in or out, gives `duration` s
--   of `bonus` more damage dealt and `mitigation` less damage taken.
-- * tiny: Shrink's form: every hit is a critical hit, `tinyBonus` harder on top; `evade` of robot, boss and PvP
--   attacks miss outright.
-- * regen: Wild Mend (Beast, self-healing nate approved): `value` of max health each second, ticks inside the buff.

local ShiftRules = {}

-- Damage dealt and damage taken multipliers from Adapt at `now` (1, 1 outside the window or for other passives)
function ShiftRules.adapt(passive: any, now: number, adaptUntil: number?): (number, number)
	if passive and passive.id == "Adapt" and now < (adaptUntil or 0) then
		return 1 + passive.bonus, 1 - passive.mitigation
	end
	return 1, 1
end

-- When the Adapt window ends after a change of form at `now` (nil for a class without Adapt)
function ShiftRules.adaptUntil(passive: any, now: number): number?
	if passive and passive.id == "Adapt" then
		return now + passive.duration
	end
	return nil
end

-- A tiny hero's hit: (is a crit, the extra multiplier on top of the crit)
function ShiftRules.tinyHit(tinyBonus: number?, inTiny: boolean): (boolean, number)
	if tinyBonus ~= nil and inTiny then
		return true, 1 + tinyBonus
	end
	return false, 1
end

-- Does an attack miss a tiny hero? roll is a uniform 0..1 number
function ShiftRules.evades(evade: number, roll: number, fromFoe: boolean): boolean
	return fromFoe and evade > 0 and roll < evade
end

-- Wild Mend's ticks: seconds after the cast (inside the buff) and the share of max health each heals
function ShiftRules.regenTicks(eff: any): { number }
	local out = {}
	local n = math.max(1, math.floor((eff.duration or 0) + 0.5))
	for k = 1, n do
		table.insert(out, k - 0.5)
	end
	return out
end

-- The whole share of max health a Wild Mend heals
function ShiftRules.regenTotal(eff: any): number
	return #ShiftRules.regenTicks(eff) * (eff.value or 0)
end

-- (polish pass 17) a hero's hit radius for PvP hit checks on the body's form scale (Grow 2.4, Titan Form 4, the
-- Chimera 3, Shrink 0.4): a 2.5-stud ball at a Titan's hip missed most of the drawn body, a tiny hero's was bigger
-- than it. Clamped to a sane range.
function ShiftRules.bodyRadius(base: number, scale: number?): number
	return base * math.clamp(scale or 1, 0.4, 4)
end

-- (polish pass 41) does the running form stay? A super's form (Titan Form, the Chimera, Mech Suit, Siege Mode, Apex
-- Rampage) is never cut short by a skill's form: Grow or Shrink in a Titan Form, or Prowler Shift, Ramhorn Charge or
-- Wild Wings in the Chimera, used to end the super's body (Morph's 10 to 13 s form skills cut the 8 s Chimera to about
-- 3 s). The skill still does everything else. `cur`: the running form's ability (hero.formEff), `untilT` its end.
function ShiftRules.keepsForm(cur: any?, untilT: number?, now: number, new: any): boolean
	return cur ~= nil and cur.slot == "super" and new.slot ~= "super" and untilT ~= nil and now < untilT
end

return ShiftRules
