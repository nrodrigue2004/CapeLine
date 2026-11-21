-- SoulRules: the Soul path's rules as plain data (id Spirit, shown as Soul since the rework, 2026-11-21; nate:
-- "Spirit abilites are kinda lame." and the "Mix" pick). CombatService runs the moves; this is what it asks, so
-- Lune can test it:
-- * Soul Fire: who burns at the cast (the robot hit, then the robots linked to it by Soul Chains, at most burnMax)
--   and where the fire jumps each second (the nearest robot not yet alight within `spread` of a burning one)
-- * Spectral Double: how much of a hit the double copies (its buff value, robots only, never a tick)
-- * Soul Harvest: what one fallen robot gives back (value x max health), and how many a cast may count
-- * Soul Colossus: the end hit's growth for every robot whose core it tore out (feed, at most feedMax)
-- Robots are { id, x, y, z }; nothing here touches an Instance.

local SoulRules = {}

export type Spot = { id: number, x: number, y: number, z: number }

local function dist2(a: Spot, b: Spot): number
	local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
	return dx * dx + dy * dy + dz * dz
end

-- Who catches fire when Soul Fire lands on `first`: it, then every robot linked to it (in order), at most `max`
function SoulRules.burnStart(first: number, linked: { number }?, max: number): { number }
	local out = { first }
	local list: { number } = linked or {}
	for _, id in list do
		if #out >= max then
			break
		end
		if not table.find(out, id) then
			table.insert(out, id)
		end
	end
	return out
end

-- The next robot the fire jumps to: the nearest robot not alight within `radius` of any burning one (nil: none,
-- or the fire is already at `max`). burning: the spots of the robots alight now; near: robots round them.
function SoulRules.spreadPick(burning: { Spot }, near: { Spot }, radius: number, max: number): number?
	if #burning == 0 or #burning >= max or radius <= 0 then
		return nil
	end
	local lit = {}
	for _, b in burning do
		lit[b.id] = true
	end
	local best, bestD = nil, radius * radius
	for _, c in near do
		if not lit[c.id] then
			for _, b in burning do
				local d = dist2(b, c)
				if d <= bestD then
					best, bestD = c.id, d
				end
			end
		end
	end
	return best
end

-- The share of a hit the Spectral Double copies: its buff value on a robot's direct hit, 0 on a tick, a copy of a
-- copy, a player (PvP stays one hit a hit) or when no double stands
function SoulRules.mirrorShare(value: number?, tick: boolean, mirrored: boolean, pvp: boolean): number
	if not value or value <= 0 or tick or mirrored or pvp then
		return 0
	end
	return math.min(value, 0.75)
end

-- What one fallen robot heals a hero under Soul Harvest (a share of its max health), and whether the cast still
-- counts it: left is how many the cast has left (harvestMax)
function SoulRules.harvestHeal(maxHealth: number, value: number, left: number): number
	if left <= 0 or value <= 0 then
		return 0
	end
	return maxHealth * value
end

-- Soul Colossus: the end hit's multiplier after tearing the cores out of `count` robots
function SoulRules.feedMult(feed: number?, feedMax: number?, count: number): number
	if not feed or feed <= 0 or count <= 0 then
		return 1
	end
	return 1 + math.min(feedMax or 0.5, feed * count)
end

return SoulRules
