--!strict
-- MirrorCopy: the Mimic path's Mirror Double as a true copy of its hero (nate 2026-11-22: "mimic ability should have
-- some sort of ability that creates a copy of player"). It is still a summoned minion (Config.Minions.kinds.mirror,
-- MinionService, Shared.MinionRules); this holds the sums that make it a copy, the same on the server and devices:
--   * moves: which of the hero's own loadout moves the copy fights with (its basic and the attacking skills it has
--     slotted; never a travel move, a summon, a buff, a super, or a weapon's move), in a fixed rotation
--   * coeff and area: each copied move lands at Config.Mimic.copy.share of its own power (the hero's stats, so it
--     scales with level and gear: nothing sold changes it), an area move on a few robots round the target at most
--   * reveal: a copy fools players only for a moment: past `reveal` s every device shows its mirror marker and outline
--     (its own hero and allies see it at once)
--   * clip: the hero animation it plays (Shared.HeroAnim: the sprint stride, the copied move's own cast clip, a flinch)
--   * trim: the parts a device drops off a cloned body over its preset's part cap (extras first, never the body)
--   * shards: how many glass shards it pops into when destroyed
-- Pure: no Roblox types, so Lune tests it.

local HeroAnim = if script then require((script :: any).Parent.HeroAnim) else (require :: any)("./HeroAnim")

local MirrorCopy = {}

-- the shapes a copy can throw (single hits and small areas; channels, rides, walls and summons are left to the hero)
local AREA = { cone = true, arc = true, area = true, place = true, nova = true }

-- May the copy use this ability row?
function MirrorCopy.usable(row: any, cfg: any): boolean
	if type(row) ~= "table" then
		return false
	end
	if (row.coeff or 0) <= 0 or not cfg.shapes[row.shape or ""] then
		return false
	end
	if row.travel or row.minions or row.decoy or row.buff or row.weapon or row.slot == "super" then
		return false
	end
	if row.channel or row.summon or row.mimicGiant then
		return false
	end
	return true
end

-- The copy's moves from its hero's loadout ({ basic, skills }), as ability ids in the order it uses them: the basic
-- between each skill (basic, skill 1, basic, skill 2...), at most cfg.moves skills; `list` is Config.Abilities.list.
-- With nothing usable it falls back to cfg.fallback (the Mimic basic).
function MirrorCopy.moves(loadout: any, list: { [string]: any }, cfg: any): { string }
	local out: { string } = {}
	local basic = loadout and loadout.basic
	local basicOk = basic ~= nil and MirrorCopy.usable(list[basic], cfg)
	local skills: { string } = {}
	for _, id in (loadout and loadout.skills) or {} do
		if #skills >= cfg.moves then
			break
		end
		if MirrorCopy.usable(list[id], cfg) and not table.find(skills, id) then
			table.insert(skills, id)
		end
	end
	if #skills == 0 then
		table.insert(out, if basicOk then basic else cfg.fallback)
		return out
	end
	for _, id in skills do
		if basicOk then
			table.insert(out, basic)
		end
		table.insert(out, id)
	end
	return out
end

-- The move for the copy's n-th attack (n from 1)
function MirrorCopy.pick(moves: { string }, n: number): string?
	if #moves == 0 then
		return nil
	end
	return moves[(math.max(1, n) - 1) % #moves + 1]
end

-- The power a copied move lands at: its own coeff x the share (at least cfg.minCoeff)
function MirrorCopy.coeff(row: any, share: number, cfg: any): number
	return math.max(cfg.minCoeff, (row.coeff or 0) * share)
end

-- How wide a copied move hits round its target (0: the target alone), never past cfg.areaMax
function MirrorCopy.area(row: any, cfg: any): number
	if not AREA[row.shape or ""] then
		return 0
	end
	return math.min(cfg.areaMax, row.radius or row.range or 6)
end

-- Its structure damage (Destruction pillar: the copy's blows crack the street too, at its share)
function MirrorCopy.struct(row: any, share: number, cfg: any): number
	return math.min(cfg.structMax, math.floor((row.structDmg or 0) * share + 0.5))
end

-- Does this device show the copy's marker and outline? mine: the device's own hero's copy (or an ally's)
function MirrorCopy.revealed(age: number, cfg: any, mine: boolean): boolean
	return mine or age >= cfg.reveal
end

-- The share of an enemy player's hit that reaches a copy (it is low health and glass: one or two blows pop it)
function MirrorCopy.pvpTaken(damage: number, cfg: any): number
	return math.max(0, damage) * cfg.pvpTaken
end

-- The clip it plays now. state: Shared.MinionRules.STATE's; row: the copied move of its latest attack (nil none);
-- since: seconds since that attack; hurtSince: seconds since it was last hit
function MirrorCopy.clip(
	state: number,
	row: any?,
	step: number,
	since: number,
	hurtSince: number,
	walkState: number
): (string?, string?)
	local action: string? = nil
	if row and since < 0.6 then
		action = HeroAnim.castClip(row, nil, step)
	elseif hurtSince < 0.35 then
		action = "flinch"
	end
	local base: string? = if state == walkState then "runFast" else nil
	return base, action
end

-- Which parts to drop off a cloned body over the cap: parts = { { volume, body } } (body: one of the rig's own 16);
-- returns their indexes, smallest extras first. The body is never trimmed.
function MirrorCopy.trim(parts: { { any } }, cap: number): { number }
	local extras = {}
	for i, p in parts do
		if not p[2] then
			table.insert(extras, i)
		end
	end
	local over = #parts - cap
	if over <= 0 then
		return {}
	end
	table.sort(extras, function(a, b)
		if parts[a][1] == parts[b][1] then
			return a < b
		end
		return parts[a][1] < parts[b][1]
	end)
	local out = {}
	for k = 1, math.min(over, #extras) do
		table.insert(out, extras[k])
	end
	return out
end

-- How many glass shards it pops into on this preset
function MirrorCopy.shards(cfg: any, preset: string): number
	return cfg.shards[preset] or cfg.shards.medium
end

-- How many true copies a device draws at once on this preset (past it, the chrome stand-in)
function MirrorCopy.drawCap(cfg: any, preset: string): number
	return cfg.draw[preset] or cfg.draw.medium
end

return MirrorCopy
