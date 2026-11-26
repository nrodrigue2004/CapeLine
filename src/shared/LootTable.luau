--!strict
-- LootTable: server-rolled drops (spec: Drops). Pure, so Lune checks every source's odds over 10,000
-- rolls and the pity rules. LootService calls roll() and stores the pieces; the client only ever gets
-- the result.
--   roll(config, rng, source, ctx) -> { tier names }, pity changed
-- ctx = { level = hero level, pity = { epic, legendary } (changed in place), noPity = true for odds tests }
-- Level gates: a tier above the hero's level gate (Epic 20, Legendary 30, Mythic 40) drops one tier lower. Fixed
-- story rewards skip the gate (the spec names them outright).

local LootTable = {}

type RngLike = { next: (any) -> number, int: (any, number, number) -> number }

local function pick(config: any, rng: RngLike, odds: { [string]: number }): string
	local order = config.Gear.tierOrder
	local total = 0
	for _, tier in order do
		total += odds[tier] or 0
	end
	local r = rng:next() * total
	for _, tier in order do
		local w = odds[tier] or 0
		if r < w then
			return tier
		end
		r -= w
	end
	return order[1]
end

-- The highest tier this hero's level allows, at or below `tier`
function LootTable.gate(config: any, tier: string, level: number): string
	local g = config.Gear
	local idx = table.find(g.tierOrder, tier) :: number
	while idx > 1 do
		local need = g.tierLevel[g.tierOrder[idx]]
		if not need or level >= need then
			break
		end
		idx -= 1
	end
	return g.tierOrder[idx]
end

-- A source's chance of a piece at a hero level (polish pass 2, 2026-11-23): a `rookie` row raises it below its level
-- (incidents: 12% left half of new heroes with no gear at all from their first half hour of incidents)
function LootTable.chance(src: any, level: number): number
	local r = src.rookie
	if r and level < r.below then
		return math.max(src.chance or 1, r.chance)
	end
	return src.chance or 1
end

function LootTable.roll(config: any, rng: RngLike, source: string, ctx: { [string]: any }): { string }
	local L = config.Loot
	local src = L.sources[source]
	assert(src, "unknown loot source " .. tostring(source))
	local level = ctx.level or 1
	local pity = ctx.pity or { epic = 0, legendary = 0 }
	local out: { string } = {}
	if src.chance and rng:next() >= LootTable.chance(src, level) then
		return out
	end
	if src.fixed then
		for _, tier in src.fixed do
			table.insert(out, tier)
		end
	else
		for _ = 1, src.pieces do
			table.insert(out, pick(config, rng, src.odds))
		end
	end
	local tl = config.Gear.tierLevel or {}
	if src.mvp then
		-- the MVP's piece is Legendary at 8%, and the 15th roll in a row without one is Legendary. (polish pass 2,
		-- 2026-11-23) Below the Legendary gate the roll cannot give one, so its pity neither counts nor is spent: a
		-- level 25 MVP's 15th roll used to reset the pity on a piece the gate turned back into an Epic
		local open = level >= (tl.Legendary or 0)
		local hit = rng:next() < src.legendary
		if not open then
			hit = false
		elseif not hit and not ctx.noPity and pity.legendary + 1 >= L.pity.legendary then
			hit = true
		end
		if hit then
			out[1] = "Legendary"
			pity.legendary = 0
		elseif open then
			pity.legendary += 1
		end
	end
	if src.upgrade and rng:next() < src.legendary then
		out[1] = "Legendary" -- a Heroic finale's roll (Config.Loot storyHeroicFinale): no pity, gated below
	end
	if src.boss and level < (tl.Epic or 0) then
		-- (polish pass 2) below the Epic gate a boss's pieces gate down to Rare: the pity waits for the hero to reach
		-- the gate instead of being spent on a Rare (the 5th boss of a level 12 hero reset it and gave nothing more)
		pity.epic = pity.epic or 0
	elseif src.boss then
		local hasEpic = false
		for _, tier in out do
			if tier == "Epic" or tier == "Legendary" then
				hasEpic = true
			end
		end
		if not hasEpic and not ctx.noPity and pity.epic + 1 >= L.pity.epic then
			out[1] = "Epic"
			hasEpic = true
		end
		pity.epic = if hasEpic then 0 else pity.epic + 1
	end
	if not (source == "story" or source == "storyFinale") then
		for i, tier in out do
			out[i] = LootTable.gate(config, tier, level)
		end
	end
	return out
end

-- Mythic (Phase 2, 2026-11-23; Config.Loot.mythic): one roll per hero per defeated world boss, by the hero's
-- contribution tier ("participant", "contributor", "mvp"; "floor" and anything else roll nothing). Below the level
-- gate nothing rolls and the pity stays put. ctx = { level, pity (pity.mythic changed in place), noPity }.
-- Returns true when the hero gets a Mythic piece. Mythic is in no loot table: this is its only way in.
function LootTable.mythic(config: any, rng: RngLike, bossTier: string, ctx: { [string]: any }): boolean
	local M = config.Loot.mythic
	local chance = M and M.chance[bossTier]
	if not chance or (ctx.level or 1) < M.level then
		return false
	end
	local pity = ctx.pity or {}
	local miss = pity.mythic or 0
	local hit = rng:next() < chance
	if not hit and not ctx.noPity and miss + 1 >= M.pity then
		hit = true
	end
	pity.mythic = if hit then 0 else miss + 1
	return hit
end

-- (polish pass 30; Config.Loot.legendary) the Legendary roll of a defeated world boss's participant or top-50% hero
-- (the MVPs roll theirs in roll's bossMvp). Level-gated at the Legendary tier's level (below it nothing rolls and the
-- pity stays put); it shares pity.legendary with the MVP roll. ctx = { level, pity, noPity }. True: a Legendary piece.
function LootTable.legendary(config: any, rng: RngLike, bossTier: string, ctx: { [string]: any }): boolean
	local G = config.Loot.legendary
	local chance = G and G.chance[bossTier]
	local gate = (config.Gear.tierLevel or {}).Legendary or 0
	if not chance or (ctx.level or 1) < gate then
		return false
	end
	local pity = ctx.pity or {}
	local miss = pity.legendary or 0
	local hit = rng:next() < chance
	if not hit and not ctx.noPity and miss + 1 >= config.Loot.pity.legendary then
		hit = true
	end
	pity.legendary = if hit then 0 else miss + 1
	return hit
end

-- The odds as shown in the Loot Info screen: { { source name, "Common 70%, Uncommon 28%, ..." } }
function LootTable.infoRows(config: any): { { string } }
	local L = config.Loot
	local rows = {}
	for _, key in L.order do
		local src = L.sources[key]
		local parts = {}
		if src.fixed then
			table.insert(parts, table.concat(src.fixed, " + "))
		else
			for _, tier in config.Gear.tierOrder do
				local w = src.odds[tier]
				if w then
					table.insert(parts, string.format("%s %d%%", tier, w))
				end
			end
		end
		local text = table.concat(parts, ", ")
		if src.chance then
			text = string.format("%d%% chance of a piece: %s", math.floor(src.chance * 100 + 0.5), text)
			if src.rookie then
				text ..= string.format(
					" (%d%% below level %d)",
					math.floor(src.rookie.chance * 100 + 0.5),
					src.rookie.below
				)
			end
		elseif src.pieces > 1 and not src.fixed then
			text = string.format("%d pieces, each %s", src.pieces, text)
		end
		if src.legendary then
			text ..= string.format("; Legendary %d%%", math.floor(src.legendary * 100 + 0.5))
		end
		table.insert(rows, { src.name, text })
	end
	local pityText = string.format(
		"The %dth boss in a row with no Epic gives an Epic; the %dth MVP roll in a row with no Legendary gives a Legendary",
		L.pity.epic,
		L.pity.legendary
	)
	local LG = L.legendary
	if LG then
		-- (polish pass 30) every defeated boss's Legendary roll, not only the MVP's, shares that pity
		pityText = string.format(
			"The %dth boss in a row with no Epic gives an Epic. A defeated boss rolls a Legendary (level %d+): participant %s%%, top 50%% %s%%, MVP %d%%; the %dth such roll in a row with none gives one",
			L.pity.epic,
			config.Gear.tierLevel.Legendary,
			tostring(LG.chance.participant * 100),
			tostring(LG.chance.contributor * 100),
			math.floor(L.sources.bossMvp.legendary * 100 + 0.5),
			L.pity.legendary
		)
	end
	local M = L.mythic
	if M then
		-- the Mythic roll shares this row (the screen lists one row per source, then pity, then the gates)
		pityText ..= string.format(
			". %s (level %d+, a defeated boss): participant %s%%, top 50%% %s%%, MVP %s%%; the %dth such boss in a row with no Mythic gives one",
			M.name,
			M.level,
			tostring(M.chance.participant * 100),
			tostring(M.chance.contributor * 100),
			tostring(M.chance.mvp * 100),
			M.pity
		)
	end
	table.insert(rows, { "Pity", pityText })
	table.insert(rows, {
		"Level gates",
		string.format(
			"Epic from level %d, Legendary from level %d, Mythic from level %d",
			config.Gear.tierLevel.Epic,
			config.Gear.tierLevel.Legendary,
			config.Gear.tierLevel.Mythic
		),
	})
	return rows
end

return LootTable
