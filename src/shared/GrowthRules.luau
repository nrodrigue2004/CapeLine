--!strict
-- GrowthRules: a hero's growth you can see (nate's overhaul doc 3H, 2026-12-25: "visible power growth: dent a car at
-- level 1, throw it through a building at max"). How far its hits throw robots, how far it throws things, how big the
-- blow looks, what a body it sent into a wall does to it, what a heavy hit does to a car, and how many buildings one
-- throw goes through. Damage is not here and PvP keeps its own caps (Config.Pvp.knock). Numbers in
-- Config.Brawl.growth. Pure. Also the hero entrance: a drop from high up (Config.Brawl.entrance).

local GrowthRules = {}

local function lerp(r: { number }, t: number): number
	return r[1] + (r[2] - r[1]) * t
end

-- 0 at level 1 to 1 at `full`
function GrowthRules.share(G: any, level: number?): number
	return math.clamp(((level or 1) - 1) / math.max(1, G.full - 1), 0, 1)
end

-- key: "knock", "throw", "impact" or "wall"
function GrowthRules.mult(G: any, key: string, level: number?): number
	return lerp(G[key], GrowthRules.share(G, level))
end

-- What a heavy hit does to a car beside it: "dent" (it rocks and dents), "flip" (it goes over) or "wreck" (it flies and
-- goes through what it meets)
function GrowthRules.car(G: any, level: number?): string
	local l = level or 1
	if l >= G.car.wreck then
		return "wreck"
	elseif l >= G.car.dent then
		return "flip"
	end
	return "dent"
end

-- How many buildings one throw may carry a robot through
function GrowthRules.buildings(G: any, level: number?, big: boolean?): number
	local list = G.buildings
	local i = math.clamp(math.floor(GrowthRules.share(G, level) * #list) + 1, 1, #list)
	return if big then list[i] else math.max(1, list[i] - 1)
end

-- An entrance: how hard a drop of `fall` studs lands (0..1), or nil when it is just a landing
function GrowthRules.entrance(E: any, fall: number): number?
	if fall < E.minDrop then
		return nil
	end
	return math.clamp((fall - E.minDrop) / math.max(1, E.full - E.minDrop), 0, 1)
end

return GrowthRules
