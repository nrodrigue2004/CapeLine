--!strict
-- EnergyRules: the Energy path's rules as plain maths (Elemental, 2026-11-21; nate: "I feel like we are missing
-- shapeshifting, sound, energy, magnetism", the Mix pick), so Lune tests what the server (HeroService,
-- CombatService, ThrowService) and the devices (Fx.EnergyFx) do.
-- * store: Kinetic Sink keeps what the hero takes while its sink is open (the damage after mitigation and PvP
--   compression, as HeroService.damage takes it off), never more than `full` x max health. The release hits
--   1 + absorbMax x (store / full store) harder, so a full store is capped and a sink that took nothing is a plain
--   burst. Healing never empties it and a new sink starts from nothing.
-- * overcharge: while Burn Bright lasts the hero's basic hits detonate; at most `max` hits of one cast go off (a
--   chain basic never sets off a whole crowd), robots and flagged heroes alike (pvpHit compresses a player's).
-- * pitch: Primed Pitch's blast is `prime` x harder when it charged a real car or prop; the plasma ball it throws
--   with nothing in reach is the plain blast. Its capstone's sparks land in a ring round the blast.

local EnergyRules = {}

export type Store = { stored: number, full: number, untilT: number }
export type Over = { untilT: number, coeff: number, radius: number, max: number, struct: number }

-- A new sink: nothing stored, a full store of `full` x maxHealth, open until untilT
function EnergyRules.open(maxHealth: number, full: number, untilT: number): Store
	return { stored = 0, full = math.max(1, maxHealth * full), untilT = untilT }
end

-- Store `amount` taken at `now` (false when the sink is shut or the hit is nothing); never past the full store
function EnergyRules.store(s: Store?, amount: number, now: number): boolean
	if not s or now >= s.untilT or amount <= 0 then
		return false
	end
	s.stored = math.min(s.full, s.stored + amount)
	return true
end

-- How full the store is, 0 to 1
function EnergyRules.share(s: Store?): number
	if not s or s.full <= 0 then
		return 0
	end
	return math.clamp(s.stored / s.full, 0, 1)
end

-- The release's multiplier on its burst: 1 empty, 1 + absorbMax full
function EnergyRules.releaseMult(eff: any, s: Store?): number
	return 1 + (eff.absorbMax or 0) * EnergyRules.share(s)
end

-- The release's radius grows a little with the store (a full store a quarter wider): what devices draw too
function EnergyRules.releaseRadius(eff: any, s: Store?): number
	return (eff.radius or 12) * (1 + 0.25 * EnergyRules.share(s))
end

-- An analytics bucket for how full a store was when it went off
function EnergyRules.storeBucket(share: number): string
	if share <= 0.05 then
		return "empty"
	elseif share < 0.5 then
		return "some"
	elseif share < 0.99 then
		return "most"
	end
	return "full"
end

-- Burn Bright's state from its row (its value is the detonation's coeff)
function EnergyRules.overcharge(eff: any, untilT: number): Over
	return {
		untilT = untilT,
		coeff = eff.value or 0.45,
		radius = eff.overRadius or 7,
		max = eff.overMax or 2,
		struct = eff.overStruct or 0,
	}
end

-- True while Burn Bright lasts
function EnergyRules.overcharged(o: Over?, now: number): boolean
	return o ~= nil and now < o.untilT
end

-- Which hits of a basic cast detonate: the first `max` (a plan's hits, { c = candidate }), in hit order
function EnergyRules.overchargeHits(hits: { any }, max: number): { any }
	local out = {}
	for _, h in hits do
		if #out >= max then
			break
		end
		if h.c then
			table.insert(out, h.c)
		end
	end
	return out
end

-- Primed Pitch's landing multiplier: `prime` when it charged a real thing, 1 for the plasma ball
function EnergyRules.pitchMult(eff: any, took: boolean): number
	return if took then (eff.prime or 1) else 1
end

-- Where the k-th of n capstone sparks lands round the blast (a ring of `radius`, the first one ahead)
function EnergyRules.clusterSpot(k: number, n: number, radius: number): (number, number)
	local a = (k - 1) / math.max(1, n) * math.pi * 2
	return math.sin(a) * radius, -math.cos(a) * radius
end

-- The analytics kind of a move that lets energy go (nil: it does not)
function EnergyRules.releaseKind(eff: any): string?
	if eff.absorb then
		return "sink"
	elseif eff.prime then
		return "pitch"
	end
	return nil
end

return EnergyRules
