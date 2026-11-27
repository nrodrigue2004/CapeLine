--!strict
-- GearMath: every gear number as pure maths (spec: Tiers, slots and piece budget; Style collection,
-- salvage and upgrade; Epic sets; Legendary and Mythic perks; the Mythic aura cap). Lune tests run it; the server rolls with it and the
-- client shows the same numbers. A piece is a plain table (the spec's Piece record):
--   id, slot (1-8), tier (1-6), ilvl, up (0-10), main (base value of the slot's main stat),
--   bonus = { { stat index, base value } }, set (0 or set index), perk (0 or perk index),
--   gadget (0 or gadget index), style (style id), retunes, seed
-- Upgrades scale every stat by 1 + 4% x up when stats are read; the saved values never change.

local GearMath = {}

export type Piece = {
	id: number,
	slot: number,
	tier: number,
	ilvl: number,
	up: number,
	main: number,
	bonus: { { number } },
	set: number,
	perk: number,
	gadget: number,
	style: number,
	retunes: number,
	seed: number,
}

export type Totals = {
	stats: { [string]: number },
	gearScore: number,
	sets: { [string]: number }, -- set name -> pieces worn
	perks: { [string]: boolean },
	gadget: string?,
	setDamage: { [string]: number }, -- power set -> damage bonus (2-piece)
	abilityMods: { [string]: { any } }, -- ability id -> mods (4-piece), applied after ranks
	mythic: number, -- Mythic pieces worn (the red aura shows while it is above 0; GearService sets the attribute)
}

type RngLike = { next: (any) -> number, int: (any, number, number) -> number }

local function G(config: any): any
	return config.Gear
end

function GearMath.slotName(config: any, piece: Piece): string
	return G(config).slotOrder[piece.slot]
end

function GearMath.tierName(config: any, piece: Piece): string
	return G(config).tierOrder[piece.tier]
end

function GearMath.tierIndex(config: any, name: string): number
	return table.find(G(config).tierOrder, name) or 1
end

function GearMath.slotIndex(config: any, name: string): number
	return table.find(G(config).slotOrder, name) or 1
end

function GearMath.mainStat(config: any, piece: Piece): string?
	return G(config).slots[GearMath.slotName(config, piece)].main
end

-- Budget at roll time: round(ilvl x 1.5 x tier mult). Gadgets have none.
function GearMath.baseBudget(config: any, slot: string, tier: string, ilvl: number): number
	local g = G(config)
	if not g.slots[slot].main then
		return 0
	end
	return math.floor(ilvl * g.budget.perIlvl * g.tiers[tier].mult + 0.5)
end

function GearMath.upgradeMult(config: any, up: number): number
	return 1 + G(config).upgrade.perStep * up
end

-- The budget including upgrades (what gear score adds up)
function GearMath.budget(config: any, piece: Piece): number
	local base = GearMath.baseBudget(
		config,
		GearMath.slotName(config, piece),
		GearMath.tierName(config, piece),
		piece.ilvl
	)
	return math.floor(base * GearMath.upgradeMult(config, piece.up) + 0.5)
end

-- The piece's stats with upgrades: { Might = 12, Focus = 4 }
function GearMath.stats(config: any, piece: Piece): { [string]: number }
	local g = G(config)
	local out = {}
	local mult = GearMath.upgradeMult(config, piece.up)
	local main = GearMath.mainStat(config, piece)
	if main then
		out[main] = math.floor(piece.main * mult + 0.5)
	end
	for _, b in piece.bonus do
		local name = g.stats[b[1]]
		if name then
			out[name] = (out[name] or 0) + math.floor(b[2] * mult + 0.5)
		end
	end
	return out
end

-- (after polish pass 39, Lane B 2026-11-27) the stat changes from wearing `piece` over `worn`, in the stats' own
-- order, biggest first, zeros left out: { { name, delta } }. A card's BETTER line shows these, not the budget.
function GearMath.statDelta(config: any, piece: Piece, worn: Piece): { { any } }
	local a, b = GearMath.stats(config, piece), GearMath.stats(config, worn)
	local out = {}
	for i, name in G(config).stats do
		local d = (a[name] or 0) - (b[name] or 0)
		if d ~= 0 then
			table.insert(out, { name, d, i })
		end
	end
	table.sort(out, function(x, y)
		if math.abs(x[2]) ~= math.abs(y[2]) then
			return math.abs(x[2]) > math.abs(y[2])
		end
		return x[3] < y[3]
	end)
	for _, r in out do
		r[3] = nil
	end
	return out
end

-- The deltas as card text: "+12 Might, +4 Focus, -3 Resolve" (at most `max`, 3 by default; "" when none)
function GearMath.deltaText(config: any, piece: Piece, worn: Piece, max: number?): string
	local parts = {}
	for i, r in GearMath.statDelta(config, piece, worn) do
		if i > (max or 3) then
			break
		end
		table.insert(parts, string.format("%s%d %s", if r[2] > 0 then "+" else "", r[2], r[1]))
	end
	return table.concat(parts, ", ")
end

-- The highest item level a drop can have: the level cap plus the spread (52 with the cap at 50)
function GearMath.ilvlMax(config: any): number
	return config.Stats.levelCap + G(config).ilvlSpread
end

-- Item level for a drop: zone level +- spread, at least 1
function GearMath.itemLevel(config: any, rng: RngLike, zoneLevel: number): number
	local g = G(config)
	return math.clamp(zoneLevel + rng:int(-g.ilvlSpread, g.ilvlSpread), 1, GearMath.ilvlMax(config))
end

-- The style a new piece shows: a set's look, a Legendary look, or one from the slot's pool for its tier
function GearMath.styleId(slotIdx: number, n: number): number
	return slotIdx * 64 + n
end

function GearMath.styleParts(id: number): (number, number)
	return id // 64, id % 64
end

function GearMath.styleRow(config: any, id: number): any?
	local g = G(config)
	local slotIdx, n = GearMath.styleParts(id)
	local slot = g.slotOrder[slotIdx]
	if not slot then
		return nil
	end
	if n > g.setStyleBase and n <= g.setStyleBase + #g.setOrder then
		local setName = g.setOrder[n - g.setStyleBase]
		return {
			n = n,
			name = setName .. " " .. g.slots[slot].name,
			shape = "set",
			set = setName,
			slot = slot,
		}
	elseif n == g.legendaryStyleN then
		return { n = n, name = "Gilded " .. g.slots[slot].name, shape = "gilded", slot = slot }
	end
	for _, row in g.styles[slot] do
		if row.n == n then
			return row
		end
	end
	return nil
end

-- A style row's look in Config.GearArt (its meshes, art/blender/gear.py): "<slot>:<shape>", the set looks
-- "<slot>:set:<Set>" and the gilded Legendary look "<slot>:gilded"
function GearMath.lookKey(slot: string, row: any): string
	if row.shape == "set" then
		return slot .. ":set:" .. tostring(row.set)
	elseif row.shape == "gilded" then
		return slot .. ":gilded"
	end
	return slot .. ":" .. tostring(row.shape)
end

-- Every style id that can exist (the collection screen lists these)
function GearMath.allStyles(config: any): { number }
	local g = G(config)
	local out = {}
	for slotIdx, slot in g.slotOrder do
		for _, row in g.styles[slot] do
			table.insert(out, GearMath.styleId(slotIdx, row.n))
		end
		if g.slots[slot].main then
			if table.find(g.setSlots, slot) then
				for i in g.setOrder do
					table.insert(out, GearMath.styleId(slotIdx, g.setStyleBase + i))
				end
			end
			table.insert(out, GearMath.styleId(slotIdx, g.legendaryStyleN))
		end
	end
	return out
end

local function pickStyle(
	config: any,
	rng: RngLike,
	slot: string,
	tier: string,
	set: number,
	perk: number
): number
	local g = G(config)
	local slotIdx = table.find(g.slotOrder, slot) :: number
	if set > 0 then
		return GearMath.styleId(slotIdx, g.setStyleBase + set)
	end
	if perk > 0 then
		return GearMath.styleId(slotIdx, g.legendaryStyleN)
	end
	local tierIdx = table.find(g.tierOrder, tier) :: number
	local pool = {}
	for _, row in g.styles[slot] do
		local rowTier = table.find(g.tierOrder, row.tier) -- nil for boss drops: never rolled
		if rowTier and rowTier <= tierIdx then
			table.insert(pool, row.n)
		end
	end
	if #pool == 0 then
		return 0
	end
	return GearMath.styleId(slotIdx, pool[rng:int(1, #pool)])
end

-- The style id a world boss drops (shiny or not), or nil
function GearMath.bossStyle(config: any, bossId: string, shiny: boolean): number?
	local g = G(config)
	for slotIdx, slot in g.slotOrder do
		for _, row in g.styles[slot] do
			if row.boss == bossId and (row.shiny == true) == shiny then
				return GearMath.styleId(slotIdx, row.n)
			end
		end
	end
	return nil
end

-- The style a side quest gives (Gear styles with quest = name), or nil
function GearMath.questStyle(config: any, name: string): number?
	local g = G(config)
	for slotIdx, slot in g.slotOrder do
		for _, row in g.styles[slot] do
			if row.quest == name then
				return GearMath.styleId(slotIdx, row.n)
			end
		end
	end
	return nil
end

-- Roll one piece. opts: { id, gadget = true (force the gadget slot), slot = name }
function GearMath.roll(config: any, rng: RngLike, tier: string, ilvl: number, opts: { [string]: any }?): Piece
	local g = G(config)
	local o = opts or {}
	local slot: string = o.slot
	local tierRow = g.tiers[tier]
	if tierRow.bossOnly and slot == "gadget" then
		slot = nil :: any -- a Mythic is always a stat piece: main stat, 3 bonuses and a perk (2026-11-23)
	end
	if not slot then
		if o.gadget and not tierRow.bossOnly then
			slot = "gadget"
		else
			slot = g.slotOrder[rng:int(1, 7)] -- the 7 stat slots
		end
	end
	local set, perk, gadget = 0, 0, 0
	if tierRow.set and table.find(g.setSlots, slot) then
		-- (polish pass 30) opts.path, the hero's main path: an Epic set piece is that path's own set (when it has one)
		-- at Config.Loot.ownSet, else any set. Uniform over 5 sets, 4 of every 5 set pieces did nothing for a hero
		-- whose path has one (a set's bonus is its own powers' damage and one of its own skills)
		local own = 0
		for i, name in g.setOrder do
			if o.path ~= nil and g.sets[name].power == o.path then
				own = i
			end
		end
		local share = (config.Loot and config.Loot.ownSet) or 0
		if own > 0 and rng:next() < share then
			set = own
		else
			set = rng:int(1, #g.setOrder)
		end
	end
	if tierRow.perk and slot ~= "gadget" then
		perk = rng:int(1, #g.perkOrder)
	end
	if slot == "gadget" then
		gadget = rng:int(1, #g.gadgetOrder)
	end
	local budget = GearMath.baseBudget(config, slot, tier, ilvl)
	local main = 0
	local bonus = {}
	local mainName = g.slots[slot].main
	if mainName then
		local n = tierRow.bonus
		if n == 0 then
			main = budget
		else
			main = math.floor(budget * g.budget.mainShare + 0.5)
			local rest = budget - main
			local each = rest // n
			local pool = {}
			for i, name in g.stats do
				if name ~= mainName then
					table.insert(pool, i)
				end
			end
			for k = 1, n do
				local pickAt = rng:int(1, #pool)
				local stat = table.remove(pool, pickAt) :: number
				local value = if k == n then rest - each * (n - 1) else each
				table.insert(bonus, { stat, value })
			end
		end
	end
	return {
		id = o.id or 0,
		slot = table.find(g.slotOrder, slot) :: number,
		tier = table.find(g.tierOrder, tier) :: number,
		ilvl = ilvl,
		up = 0,
		main = main,
		bonus = bonus,
		set = set,
		perk = perk,
		gadget = gadget,
		style = pickStyle(config, rng, slot, tier, set, perk),
		retunes = 0,
		seed = rng:int(0, 65535),
	}
end

-- Upgrade: the Lumen Dust for the next step (nil at +10)
function GearMath.upgradeCost(config: any, piece: Piece): number?
	local u = G(config).upgrade
	local n = piece.up + 1
	if n > u.max then
		return nil
	end
	return math.floor(u.base * n ^ u.power * G(config).tiers[GearMath.tierName(config, piece)].mult + 0.5)
end

-- (polish pass 30) the Lumen Dust put into a piece's upgrades so far (every step up to piece.up)
function GearMath.upgradeSpent(config: any, piece: Piece): number
	local u = G(config).upgrade
	local mult = G(config).tiers[GearMath.tierName(config, piece)].mult
	local sum = 0
	for n = 1, math.min(piece.up or 0, u.max) do
		sum += math.floor(u.base * n ^ u.power * mult + 0.5)
	end
	return sum
end

-- (polish pass 30) salvage also gives back Config.Gear.salvage.upgradeBack of the Dust its upgrades cost: a +10
-- Legendary took about 3,000 Dust and salvaged for 170 when the hero outgrew it, so upgrading anything before the
-- level cap was a trap
function GearMath.salvageValue(config: any, piece: Piece): number
	local g = G(config)
	local back = (g.salvage.upgradeBack or 0) * GearMath.upgradeSpent(config, piece)
	return math.floor(
		g.tiers[GearMath.tierName(config, piece)].dust * (1 + piece.ilvl / g.salvage.perIlvl) + back + 0.5
	)
end

function GearMath.retuneCost(config: any, piece: Piece): number
	local g = G(config)
	return math.floor(g.retune.credits * g.tiers[GearMath.tierName(config, piece)].mult + 0.5)
end

-- Reroll bonus stat `index` to a stat the piece does not have yet (the value stays: the budget is fixed)
function GearMath.retune(config: any, rng: RngLike, piece: Piece, index: number): boolean
	local g = G(config)
	local b = piece.bonus[index]
	if not b or piece.retunes >= g.retune.max then
		return false
	end
	local main = GearMath.mainStat(config, piece)
	local pool = {}
	for i, name in g.stats do
		local taken = name == main
		for _, other in piece.bonus do
			if other[1] == i then
				taken = true
			end
		end
		if not taken then
			table.insert(pool, i)
		end
	end
	if #pool == 0 then
		return false
	end
	b[1] = pool[rng:int(1, #pool)]
	piece.retunes += 1
	return true
end

function GearMath.canWear(config: any, heroLevel: number, piece: Piece): boolean
	return piece.ilvl <= heroLevel + G(config).equipSlack
end

-- (polish pass 7, 2026-11-23) the zone level a drop for this hero rolls its item level from: the zone's, but never so
-- high that the piece could not be worn (zone + spread stays within hero level + equipSlack). A level 8 rookie at a
-- world boss the server's median put at level 30 got item level 28 to 32 pieces it could not wear for 20 levels; a
-- level 50 helping at a level 5 incident still gets level 5 gear (rewards follow the zone).
function GearMath.dropLevel(config: any, zoneLevel: number, heroLevel: number?): number
	if not heroLevel then
		return zoneLevel
	end
	local g = G(config)
	return math.max(1, math.min(zoneLevel, math.floor(heroLevel) + g.equipSlack - g.ilvlSpread))
end

-- (polish pass 30; Config.Loot.ownLevel) the zone level a piece's item level rolls from: a world boss's (`boss`) Legendary
-- and Mythic pieces at the hero's own level when that is higher than the boss's (the server's median), else the zone's
function GearMath.pieceZone(
	config: any,
	tier: string,
	boss: boolean,
	zoneLevel: number,
	heroLevel: number
): number
	local own = config.Loot and config.Loot.ownLevel
	if boss and own and own[tier] then
		return math.max(zoneLevel, heroLevel)
	end
	return zoneLevel
end

-- (polish pass 7) is `piece` an upgrade over `worn` (the piece in its slot now, nil when the slot is empty) for a hero
-- of this level? A piece the hero cannot wear yet is never better. Stat pieces compare their budget (gear score, with
-- upgrades); gadgets their tier. A new drop, the stash list and the piece card all use this one rule.
function GearMath.better(config: any, piece: Piece, worn: Piece?, heroLevel: number): boolean
	if not GearMath.canWear(config, heroLevel, piece) then
		return false
	end
	if not worn or worn.id == piece.id then
		return worn == nil
	end
	if worn.slot ~= piece.slot then
		return false
	end
	if piece.gadget > 0 or not GearMath.mainStat(config, piece) then
		-- (polish pass 39) a gadget has no stats and its tier changes nothing (Config.Gear.gadgets: one row a kind), so
		-- another gadget is a different tool, never an upgrade: a Rare Decoy was marked BETTER over a worn Common
		-- Grappling Hook (the piece card already left gadgets out)
		return false
	end
	return GearMath.budget(config, piece) > GearMath.budget(config, worn)
end

-- (polish pass 39; Config.Loot.gadgetTop) may a drop of this tier be the gadget slot? A gadget is the same tool at every
-- tier (no stats, no set, no perk), so an Epic or Legendary roll that came out a gadget (Config.Loot.gadgetChance, 6%)
-- was a Common's worth: about one boss Legendary in 17 (some 10 hours of level 30+ bosses each) was lost that way
function GearMath.gadgetOk(config: any, tier: string): boolean
	local top = config.Loot and config.Loot.gadgetTop
	if not top then
		return true
	end
	local g = G(config)
	return (table.find(g.tierOrder, tier) or 1) <= (table.find(g.tierOrder, top) or #g.tierOrder)
end

-- (polish pass 39) the Steady Beam perk (Config.Gear.perks.SteadyBeam, "Channeled powers cannot be interrupted"): the
-- share of a channel's (or a held beam's) time left that a stun, knockup or float leaves running. 0: it ends, as
-- without the perk; 1 against robots and bosses; in PvP the perk table's share (half: the hit cuts half of what is left).
-- Nothing read the perk before: 1 Legendary or Mythic perk in 9 did nothing.
function GearMath.steadyKeep(config: any, perks: { [string]: boolean }?, pvp: boolean?): number
	if not (perks and perks.SteadyBeam) then
		return 0
	end
	if not pvp then
		return 1
	end
	local row = G(config).perks.SteadyBeam
	return if row.pvp == "off" then 0 elseif row.pvp == "half" then 0.5 else 1
end

-- (polish pass 39) the Magnet Palm perk (Config.Gear.perks.MagnetPalm, "Citizen rescue range doubled; rescue speed +25%"):
-- the rescue prompt's reach (base x range) and its hold (base / (1 + speed)) for a hero with these perks. Nothing read
-- the perk before.
function GearMath.rescueReach(
	config: any,
	perks: { [string]: boolean }?,
	reach: number,
	hold: number
): (number, number)
	if not (perks and perks.MagnetPalm) then
		return reach, hold
	end
	local row = G(config).perks.MagnetPalm
	return reach * row.range, hold / (1 + row.speed)
end

-- (polish pass 39) what an unworn, un-worked piece is worth keeping in a full stash: its budget (its stats; its style is
-- already unlocked forever and its tier only changes its Dust), then its tier. A full stash compared tiers only, so a
-- level 45 Rare drop was turned to Dust while a level 10 Rare sat in the stash.
function GearMath.keepWorth(config: any, piece: Piece): number
	return GearMath.budget(config, piece) * 10 + piece.tier
end

-- (polish pass 7) a piece the player has put work into: upgraded, retuned, or a Mythic. A salvage of several pieces
-- at once never takes one (only a single salvage, after the piece card's confirm tap).
function GearMath.invested(config: any, piece: Piece): boolean
	return piece.up > 0 or piece.retunes > 0 or GearMath.isMythic(config, piece)
end

-- (polish pass 7) a piece worth keeping: invested, an Epic set piece or a perk. A full stash never auto-salvages one.
function GearMath.valued(config: any, piece: Piece): boolean
	return GearMath.invested(config, piece) or piece.set > 0 or piece.perk > 0
end

-- Add up what a hero wears: stats, gear score (7 stat slots with upgrades), sets, perks, gadget
function GearMath.totals(config: any, worn: { Piece }): Totals
	local g = G(config)
	local stats = {}
	for _, name in g.stats do
		stats[name] = 0
	end
	local score = 0
	local sets: { [string]: number } = {}
	local perks: { [string]: boolean } = {}
	local gadget = nil
	local mythic = 0
	for _, piece in worn do
		if G(config).tiers[GearMath.tierName(config, piece)].bossOnly then
			mythic += 1
		end
		for name, v in GearMath.stats(config, piece) do
			stats[name] += v
		end
		score += GearMath.budget(config, piece)
		if piece.set > 0 then
			local setName = g.setOrder[piece.set]
			sets[setName] = (sets[setName] or 0) + 1
		end
		if piece.perk > 0 then
			perks[g.perkOrder[piece.perk]] = true
		end
		if piece.gadget > 0 then
			gadget = g.gadgetOrder[piece.gadget]
		end
	end
	local setDamage: { [string]: number } = {}
	local abilityMods: { [string]: { any } } = {}
	for setName, count in sets do
		local row = g.sets[setName]
		if count >= 2 then
			setDamage[row.power] = (setDamage[row.power] or 0) + row.two.damage
		end
		if count >= 4 then
			local four = row.four
			abilityMods[four.ability] = abilityMods[four.ability] or {}
			table.insert(abilityMods[four.ability], { add = four.add, mul = four.mul, set = four.set })
		end
	end
	return {
		stats = stats,
		gearScore = score,
		sets = sets,
		perks = perks,
		gadget = gadget,
		setDamage = setDamage,
		abilityMods = abilityMods,
		mythic = mythic,
	}
end

-- (polish pass 30) the stat slot a new Mythic drops for: one of the 7 stat slots this account holds no Mythic in yet (in
-- the stash, worn or not), else any. A Mythic took a random slot, so a full set of 7 needed about 18 Mythics (a second
-- one in a slot is only Dust): about 450 hours of level 40+ bosses at about 25 hours a Mythic; now 7 (about 175).
function GearMath.mythicSlot(config: any, rng: RngLike, stash: { Piece }): string
	local g = G(config)
	local have: { [number]: boolean } = {}
	for _, p in stash do
		if GearMath.isMythic(config, p) then
			have[p.slot] = true
		end
	end
	local open = {}
	for i = 1, 7 do
		if not have[i] then
			table.insert(open, g.slotOrder[i])
		end
	end
	if #open == 0 then
		return g.slotOrder[rng:int(1, 7)]
	end
	return open[rng:int(1, #open)]
end

-- Is this a Mythic piece (a boss-only tier)?
function GearMath.isMythic(config: any, piece: Piece): boolean
	local row = G(config).tiers[GearMath.tierName(config, piece)]
	return row ~= nil and row.bossOnly == true
end

-- The Mythic aura's cap (Config.Gear.mythic.aura): which heroes a client draws it on. heroes = { { id, dist } }
-- (the camera distance of each hero wearing a Mythic; the local hero passes 0 so it always draws first). Returns
-- the ids to draw, nearest first, at most the preset's `heroes` and only inside `range`, plus the motes a second.
function GearMath.auraPick(config: any, preset: string, heroes: { { number } }): ({ number }, number)
	local A = G(config).mythic.aura
	local cap = A.heroes[preset] or A.heroes.medium
	local list = table.clone(heroes)
	table.sort(list, function(a, b)
		if a[2] ~= b[2] then
			return a[2] < b[2]
		end
		return a[1] < b[1]
	end)
	local out = {}
	for _, h in list do
		if #out >= cap or h[2] > A.range then
			break
		end
		table.insert(out, h[1])
	end
	return out, A.rate[preset] or A.rate.medium
end

-- A short description for the piece card
function GearMath.describe(config: any, piece: Piece): { string }
	local g = G(config)
	local lines = {}
	local stats = GearMath.stats(config, piece)
	local main = GearMath.mainStat(config, piece)
	if main then
		table.insert(lines, string.format("+%d %s", stats[main] or 0, main))
	end
	for _, b in piece.bonus do
		local name = g.stats[b[1]]
		table.insert(
			lines,
			string.format("+%d %s", math.floor(b[2] * GearMath.upgradeMult(config, piece.up) + 0.5), name)
		)
	end
	if piece.set > 0 then
		local setName = g.setOrder[piece.set]
		local row = g.sets[setName]
		table.insert(
			lines,
			string.format("%s set (2): %s damage +%d%%", setName, row.power, row.two.damage * 100)
		)
		table.insert(lines, string.format("%s set (4): %s", setName, row.four.text))
	end
	if piece.perk > 0 then
		local row = g.perks[g.perkOrder[piece.perk]]
		table.insert(lines, row.name .. ": " .. row.text)
	end
	if piece.gadget > 0 then
		local row = g.gadgets[g.gadgetOrder[piece.gadget]]
		table.insert(lines, string.format("%s (every %d s)", row.name, row.cd))
	end
	return lines
end

return GearMath
