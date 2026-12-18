--!strict
-- RivalRules: the rival challenges as plain rules (nate 2026-12-18; Config.Rivals). Pure, so Lune checks them;
-- RivalService runs them.
-- * free: whether a moment counts as free play (the clock toward the next challenge only runs then).
-- * due: whether a challenge comes now (enough free play since the last, not just after a fight, level met).
-- * gap: the free play until the next one (every +/- jitter, from a seed so it never reads as a timer).
-- * pick: which rival: the other side's, one you have not met first, then the one you have met least lately, never
--   one beaten for good at the top rank, never the last one twice in a row.
-- * clean / record: the save (mmo.rivals[id] = { rank, met, wins }), and what a meeting's end does to it: an escape
--   in the first meetings, a win (its rank goes up for next time), a loss (it gloats, nothing changes).
-- * hpMult / tierLevel: a rival's health over its suit's and the level its tier fights at, by rank.

local RivalRules = {}

export type Saved = { rank: number, met: number, wins: number }

export type FreeCtx = {
	level: number,
	alive: boolean,
	inPocket: boolean,
	inSafehouse: boolean,
	inCrater: boolean,
	bossFight: boolean,
	traveling: boolean,
	busy: boolean, -- a nemesis or rival encounter already on
}

function RivalRules.free(R: any, c: FreeCtx): boolean
	return R.on
		and c.level >= R.minLevel
		and c.alive
		and not c.inPocket
		and not c.inSafehouse
		and not c.inCrater
		and not c.bossFight
		and not c.traveling
		and not c.busy
end

-- Is a challenge due? played: free play this session (s); nextAt: the free play it is due at; sinceFight: s since the
-- hero last fought
function RivalRules.due(R: any, played: number, nextAt: number, sinceFight: number): boolean
	return played >= nextAt and sinceFight >= R.schedule.afterFight
end

-- The free play to the next challenge (u in [0, 1))
function RivalRules.gap(R: any, u: number): number
	local S = R.schedule
	return math.max(60, S.every + (u * 2 - 1) * S.jitter)
end

-- The other side's rivals: a Vigil hero meets villains, a Syndicate villain meets heroes
function RivalRules.sideOf(playerSide: string?): string
	return if playerSide == "villain" then "hero" else "villain"
end

-- Which rival to send (nil: none on that side), u in [0, 1) to pick among equals
function RivalRules.pick(
	R: any,
	playerSide: string?,
	saved: { [string]: Saved },
	last: string?,
	u: number
): string?
	local want = RivalRules.sideOf(playerSide)
	local fresh, known = {}, {}
	for _, id in R.order do
		local row = R.roster[id]
		if row and row.side == want and id ~= last then
			local s = saved[id]
			if not s or s.met == 0 then
				table.insert(fresh, id)
			elseif not (s.rank >= R.maxRank and s.wins >= R.maxRank) then
				table.insert(known, id)
			end
		end
	end
	local pool = if #fresh > 0 then fresh else known
	if #pool == 0 then
		return nil
	end
	if pool == known then
		-- the one met least, ties picked by u
		table.sort(pool, function(a, b)
			return (saved[a].met or 0) < (saved[b].met or 0)
		end)
		local least = saved[pool[1]].met
		local n = 0
		for _, id in pool do
			if saved[id].met == least then
				n += 1
			end
		end
		return pool[1 + math.floor(u * n) % n]
	end
	return pool[1 + math.floor(u * #pool) % #pool]
end

function RivalRules.get(saved: { [string]: Saved }, id: string): Saved
	local s = saved[id]
	if not s then
		s = { rank = 1, met = 0, wins = 0 }
		saved[id] = s
	end
	return s
end

-- Does it escape at this health share in this meeting (the first escapesUntil meetings of each rank)?
function RivalRules.escapes(R: any, s: Saved, share: number): boolean
	return s.met <= R.escapesUntil and share <= R.escapeAt
end

-- A meeting's end: "escape" (it got away), "win" (you beat it: next time it is a rank up) or "loss" (it beat you)
function RivalRules.record(R: any, s: Saved, how: string)
	if how == "win" then
		s.wins = math.min(255, s.wins + 1)
		if s.rank < R.maxRank then
			s.rank += 1
			s.met = 0 -- a new rank: its first meetings end in escapes again
		end
	end
end

function RivalRules.hpMult(R: any, rank: number): number
	return R.hpMult * (1 + R.rankHp * (math.clamp(rank, 1, R.maxRank) - 1))
end

function RivalRules.tierLevel(R: any, level: number, rank: number): number
	return level + R.rankTier * (math.clamp(rank, 1, R.maxRank) - 1)
end

-- The save made safe: known rivals only, numbers in range
function RivalRules.clean(R: any, raw: any): { [string]: Saved }
	local out: { [string]: Saved } = {}
	if type(raw) ~= "table" then
		return out
	end
	local function num(v: any, lo: number, hi: number, d: number): number
		if type(v) ~= "number" or v ~= v then
			return d
		end
		return math.clamp(math.floor(v), lo, hi)
	end
	for id, s in raw do
		if type(id) == "string" and R.roster[id] and type(s) == "table" then
			out[id] = {
				rank = num(s.rank, 1, R.maxRank, 1),
				met = num(s.met, 0, 255, 0),
				wins = num(s.wins, 0, 255, 0),
			}
		end
	end
	return out
end

return RivalRules
