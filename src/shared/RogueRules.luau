--!strict
-- RogueRules: the Rogue rework's rules as plain maths (2026-11-21; nate: "For rogue maybe we go trickster,
-- marksman, engineer." and "I think rogue class needs to have conjured up weapons.", the "Mix" pick). Gunslinger
-- (id kept) is shown as Marksman, Gadgeteer as Engineer and Shadow as Trickster. Here:
-- * Weak Spot (Marksman): a marked robot takes critical hits from the hero who marked it, weakBonus harder
-- * the construct budget: server-run constructs (Sentry Construct, Drone Buddy, Mirror Clones, Card Trap) are
--   capped per hero and per server, the oldest going first (Config.Combat.rogue)
-- * the decoy budget: decoys (Switcheroo's, Tide Mirror's, Out of Body's husk) per hero and per server
-- * Railbreaker's trench: the points along the shot where the street and the buildings break
-- * Vanishing Act's link to the Shadowcraft cloak: never longer than the cloak's own time
-- * the conjured weapon each Rogue move draws (Config.Fx.conjure; Fx.ConjureFx draws it)
-- No Roblox instances: CombatService, HeroService, StealthService, the devices and the Lune tests all use it.

local RogueRules = {}

export type Mark = { hero: number, untilT: number, bonus: number }

-- the damage multiplier a hit from hero `heroId` gets on a robot with weak spot `mark` at `now` (nil: no crit)
function RogueRules.weakMult(mark: Mark?, heroId: number, now: number): number?
	if not mark or mark.hero ~= heroId or now >= mark.untilT then
		return nil
	end
	return 1 + math.max(0, mark.bonus)
end

-- a new weak spot from a Weak Spot hit (nil when the row has none)
function RogueRules.newMark(row: any, heroId: number, now: number): Mark?
	if not row or not row.weakSpot or row.weakSpot <= 0 then
		return nil
	end
	return { hero = heroId, untilT = now + row.weakSpot, bonus = row.weakBonus or 0 }
end

-- Which entry to drop before `ownerId` adds another construct (or decoy): the owner's oldest when it is at
-- perHero, else the oldest of all when the server is at perServer, else nil. list: oldest first; owner(entry)
-- names its owner, isOne(entry) says whether it counts (constructs only, say).
function RogueRules.evict(
	list: { any },
	ownerId: any,
	perHero: number,
	perServer: number,
	owner: (any) -> any,
	isOne: ((any) -> boolean)?
): number?
	local mineFirst, allFirst = nil, nil
	local mine, all = 0, 0
	for i, e in list do
		if not isOne or isOne(e) then
			all += 1
			allFirst = allFirst or i
			if owner(e) == ownerId then
				mine += 1
				mineFirst = mineFirst or i
			end
		end
	end
	if mine >= perHero then
		return mineFirst
	elseif all >= perServer then
		return allFirst
	end
	return nil
end

-- the fields list (CombatService): which construct field to end before hero `heroId` builds another
function RogueRules.evictConstruct(fields: { any }, heroId: number, cfg: any): number?
	return RogueRules.evict(fields, heroId, cfg.constructsPerHero, cfg.constructsServer, function(f)
		return f.hero and f.hero.id
	end, function(f)
		return f.eff ~= nil and f.eff.construct == true
	end)
end

-- the decoys list (HeroService): which decoy to drop before `ownerId` sets down another
function RogueRules.evictDecoy(decoys: { any }, ownerId: number, cfg: any): number?
	return RogueRules.evict(decoys, ownerId, cfg.decoysPerHero, cfg.decoysServer, function(d)
		return d.owner
	end, function(d)
		return d.owner ~= nil
	end)
end

-- Railbreaker: n points evenly along the shot from (ox, oy, oz) to (ex, ey, ez), the first a little out from the
-- hero (never on its own feet) and the last at the end
function RogueRules.trenchPoints(
	ox: number,
	oy: number,
	oz: number,
	ex: number,
	ey: number,
	ez: number,
	n: number
): { { number } }
	local out = {}
	n = math.max(1, math.floor(n))
	for k = 1, n do
		local t = k / n
		table.insert(out, { ox + (ex - ox) * t, oy + (ey - oy) * t, oz + (ez - oz) * t })
	end
	return out
end

-- Vanishing Act: how long the linked cloak lasts (the move's selfDur, never past the cloak's own time)
function RogueRules.vanishTime(selfDur: number?, cloakTime: number): number
	return math.clamp(selfDur or 0, 0, cloakTime)
end

-- The conjured weapon a Rogue move draws in the hand (Config.Fx.conjure.moves; nil: none, a non-Rogue move)
function RogueRules.conjureKind(conjure: any, row: any): string?
	if not row or row.weapon or not conjure.sets[row.set or ""] then
		return nil
	end
	return conjure.moves[row.id or ""] or conjure.sets[row.set]
end

-- How long a conjured weapon stays in the hand after a cast before it fades (refreshed by every cast)
function RogueRules.holdTime(conjure: any, row: any): number
	if row.slot == "basic" then
		return conjure.holdBasic
	elseif row.slot == "super" then
		return conjure.holdSuper + (row.cast or 0)
	end
	return conjure.holdSkill + (row.cast or 0)
end

return RogueRules
