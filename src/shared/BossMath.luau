--!strict
-- BossMath: world boss numbers as pure functions (spec: World boss rules table; Drops > world boss rows).
-- HP at the start, the phase from the HP share, the schedule, contribution scores, reward tiers and the
-- reward list. BossSim runs the fight itself; BossService wires both to the game.

local Formulas = if script then require(script.Parent.Formulas) else (require :: any)("./Formulas")

local BossMath = {}

-- (1 + 0.1 x (L - 1)): world bosses' old straight line (Config.Boss.scale; robots follow Formulas.robotScale since
-- polish pass 23), used only without a curve and by the War-Frame up to the robots' curve start
local function levelScale(Config: any, level: number): number
	local s = Config.Boss.scale or Config.Enemies.scale -- (world bosses keep their own scale, 2026-11-23)
	return 1 + s.hpPerLevel * (level - 1)
end

-- (polish pass 20) a world boss's health at a level against its health at hp.atLevel: Config.Boss.hp.curve, the
-- typical hero's damage a second at each level against level 20's (tests/balance_sim.luau's builds and gear), read
-- between its points and on past the last two; without a curve, the old 10% a level (scale.hpPerLevel). The old
-- scale grew 3.5 times from level 5 to 40 while a typical hero's damage grew 14 times: a solo boss took 190 s at 5
-- and 39 s at 40.
function BossMath.hpScale(Config: any, level: number): number
	-- (polish pass 23) the curve is read in one place, Formulas.heroCurve, which the robots follow too
	local at = Formulas.heroCurve(Config, level)
	if not at then
		return levelScale(Config, level) / levelScale(Config, Config.Boss.hp.atLevel)
	end
	return at
end

-- Max HP: (base + perHero per hero) at level 20, scaled to the median level (BossMath.hpScale), minus the Raid prep
-- weakening (3% a clear, at most 15%), times the boss's own hpMult (bossId; 1 by default). (polish pass 20) heroesNear may be a smoothed, level-weighted crowd
-- (BossSim.followCrowd): the fight starts from the heroes near it and follows the ones fighting it
function BossMath.maxHp(
	Config: any,
	heroesNear: number,
	medianLevel: number,
	prepCleared: number,
	bossId: string?
): number
	local b = Config.Boss
	local row = bossId and b.bosses[bossId]
	local base = b.hp.base + b.hp.perHero * math.max(b.hp.crowd and b.hp.crowd.weightMin or 1, heroesNear)
	local scaled = base * BossMath.hpScale(Config, medianLevel) * (row and row.hpMult or 1) -- a boss's own share (its fight runs slower or faster)
	local weaken = math.min(b.prep.weakenMax, b.prep.weakenEach * math.max(0, prepCleared))
	return math.floor(scaled * (1 - weaken) + 0.5)
end

-- (polish pass 20) how much one fighter counts toward the boss's health: 1 at the boss's level; a hero below it counts
-- by the health curve's ratio (a typical hero's damage there against the boss's level's) (a level 6 beside a level 35 boss adds a little), never under crowd.weightMin, and a
-- hero above it never more than crowd.weightMax
function BossMath.fighterWeight(Config: any, heroLevel: number, bossLevel: number): number
	local C = Config.Boss.hp.crowd
	local w = BossMath.hpScale(Config, heroLevel) / BossMath.hpScale(Config, bossLevel)
	return math.clamp(w, C.weightMin, C.weightMax)
end

-- (polish pass 20) who counts as fighting the boss now: a hero (bot or player) still near the fight (`near`) whose
-- last hit, heal, shield, rescue or block on it was under crowd.active seconds ago, weighted by level
-- (BossMath.fighterWeight), at least crowd.weightMin (a lone new hero far below it fights a boss their size) and at
-- most crowd.cap. rows: { level, last (os.clock of the last contribution, nil = none), near }
function BossMath.crowdTarget(
	Config: any,
	rows: { { level: number, last: number?, near: boolean } },
	bossLevel: number,
	now: number
): number
	local C = Config.Boss.hp.crowd
	local n = 0
	for _, r in rows do
		if r.near and r.last and now - r.last <= C.active then
			n += BossMath.fighterWeight(Config, r.level, bossLevel)
		end
	end
	return math.clamp(n, C.weightMin, C.cap)
end

-- (polish pass 20) the crowd the boss's health follows, smoothed: it rises at crowd.rise heroes a second toward the
-- fighters now, and falls at crowd.fall a second once someone stops (crowd.active already waited for them), so a
-- wave of arrivals or a Downed pile never makes the bar jump
function BossMath.crowdStep(Config: any, cur: number, target: number, dt: number): number
	local C = Config.Boss.hp.crowd
	if target > cur then
		return math.min(target, cur + C.rise * dt)
	end
	return math.max(target, cur - C.fall * dt)
end

-- (polish pass 20) the boss's new health for a crowd, keeping its share of health: a hero joining at half health
-- adds half its health (fair to everyone already fighting), nothing from the last phase on (crowd.growUntil: the
-- crowd arriving for the finish adds no health), and a crowd that leaves takes its share with it (never a refill:
-- the share never goes up). Returns the new hp and max.
function BossMath.rescale(Config: any, hp: number, maxHp: number, wantMax: number): (number, number)
	if maxHp <= 0 or hp <= 0 then
		return hp, maxHp
	end
	local share = hp / maxHp
	if wantMax > maxHp and share <= Config.Boss.hp.crowd.growUntil then
		return hp, maxHp
	end
	local newMax = math.max(1, math.floor(wantMax + 0.5))
	return math.max(1, share * newMax), newMax
end

-- (polish pass 21) an objective's health (a cannon, generator, node or rod) for the smoothed crowd: its one-hero
-- health x (1 + crowd.objectives x (crowd - 1)), the crowd between 1 and crowd.cap. A third of a crowd or so
-- breaks them while the rest fight the boss, so a little under a third a hero keeps one about as long to break at
-- every turnout (it took a crowd a moment; tests/polish_pass21_test.luau). Solo (a crowd of 1 or less) unchanged.
function BossMath.objectiveHp(Config: any, baseHp: number, crowd: number): number
	local C = Config.Boss.hp.crowd
	local per = C.objectives or 0
	local n = math.clamp(crowd, 1, C.cap)
	return math.floor(baseHp * (1 + per * (n - 1)) + 0.5)
end

-- The War-Frame (mission 6): Config.Story.warframe.hp at its atLevel, scaled by the party's median level like any robot:
-- its own 10% a level (Boss.scale) up to the robots' curve start, then the robots' one curve (Formulas.curveScale,
-- polish pass 23; was 10% a level at every level: a level 40 replay fell in a third of level 8's time)
function BossMath.warframeHp(Config: any, partyLevel: number): number
	local w = Config.Story.warframe
	local per = (Config.Boss.scale or Config.Enemies.scale).hpPerLevel
	local at = Formulas.curveScale(Config, partyLevel, per) / Formulas.curveScale(Config, w.atLevel, per)
	return math.floor(w.hp * at + 0.5)
end

-- Phase 1 above 66%, 2 above 33%, then 3
function BossMath.phase(Config: any, hpShare: number): number
	local p = Config.Boss.phases
	if hpShare > p[1] then
		return 1
	elseif hpShare > p[2] then
		return 2
	end
	return 3
end

-- Seconds from a boss ending to the next one starting (rng: :range)
-- The week's bounty boss (list-combat 2026-11-20): one of the rotation by the weekly seed, the same on every server
function BossMath.bounty(Config: any, weekSeed: number): string
	local order = Config.Boss.order
	-- each week the next boss (was weekSeed * 7: with seven bosses that picked the same one every week; with six it
	-- was this same step, 7 being 1 more than 6)
	return order[(weekSeed + 3) % #order + 1]
end

function BossMath.nextDelay(Config: any, rng: any): number
	local e = Config.Boss.schedule.every
	return rng:range(e[1], e[2])
end

-- Which world boss comes next: the bosses take turns in Config.Boss.order (six since bosses-3, 2026-11-20), turn 0
-- first
function BossMath.nextInOrder(Config: any, turn: number): string
	local o = Config.Boss.order
	return o[turn % #o + 1]
end

-- A player who has never seen a boss joined at `now`: the next boss is no later than 6 minutes away
-- Has the next landing moved since the city last heard it? (polish pass 2, 2026-11-23) A second or more either way
function BossMath.timerMoved(sentAt: number, startAt: number): boolean
	return math.abs(startAt - sentAt) >= 1
end

-- (polish pass 20) seconds before a landing that the city is first told of it (the earliest "rises in N minutes"
-- alert, Config.Boss.schedule.alerts): from then the idle Boss.State names the boss and its site
function BossMath.alertLead(Config: any): number
	local most = 0
	for _, m in Config.Boss.schedule.alerts or {} do
		most = math.max(most, m)
	end
	return most * 60
end

function BossMath.clampForNewPlayer(Config: any, startAt: number, now: number): number
	return math.min(startAt, now + Config.Boss.schedule.firstClamp)
end

-- (polish pass 45) the boss a new account's promised first landing brings: when the next in Config.Boss.order fights
-- farther than schedule.firstNear studs from the Downtown plaza (dist(id): its arena's flat distance), the first one
-- after it that fights near; nil when the next is near already (or none is). The turn is not used up, so the far boss
-- still comes next. Was whichever was next: a level 5's first boss could be the Leviathan over the Trench 3,300 studs
-- out, or the Old Quarry's 1,650 among its level 20 incidents.
-- (polish pass 47) skipped: the turn a promised near boss already went before (BossService); that turn is never skipped
-- again, so its far boss comes next. Every fight's end promised again for any account still at 0 bosses joined (and new
-- accounts join all the time), so the Lumen Maw, the Leviathan and the Quarry Titan never came while one was on.
function BossMath.firstNear(Config: any, turn: number, dist: (string) -> number, skipped: number?): string?
	local most = Config.Boss.schedule.firstNear
	if not most or skipped == turn then
		return nil
	end
	local o = Config.Boss.order
	for k = 0, #o - 1 do
		local id = BossMath.nextInOrder(Config, turn + k)
		if dist(id) <= most then
			return if k == 0 then nil else id
		end
	end
	return nil
end

-- (polish pass 45) is (x, z) inside one of these live boss arenas ({ x, z, r } rows), padded by `pad` studs?
function BossMath.inArenas(
	arenas: { { x: number, z: number, r: number } }?,
	x: number,
	z: number,
	pad: number
): boolean
	for _, a in arenas or {} do
		local r = a.r + pad
		if r > 0 and (a.x - x) ^ 2 + (a.z - z) ^ 2 <= r * r then
			return true
		end
	end
	return false
end

export type Ledger = {
	[number]: {
		damage: number,
		support: number,
		objectives: number,
		since: number?,
		away: number?,
		last: number?, -- (polish pass 20) the last contribution (BossMath.crowdTarget)
	},
}

-- The ledger without heroes who left the server (here(id) false): they no longer take an MVP or Contributor
-- slot, nor move the median, at the fight's end or in the live standings (2026-11-18 fix)
function BossMath.present(ledger: Ledger, here: (number) -> boolean): Ledger
	local out = {}
	for id, l in ledger do
		if here(id) then
			out[id] = l
		end
	end
	return out
end

-- Contribution scores: 50% damage share + 30% support share + 20% objective share
function BossMath.scores(Config: any, ledger: Ledger): { [number]: number }
	local w = Config.Boss.contribution
	local td, ts, to = 0, 0, 0
	for _, l in ledger do
		td += l.damage
		ts += l.support
		to += l.objectives
	end
	local out = {}
	for id, l in ledger do
		local s = 0
		if td > 0 then
			s += w.damage * l.damage / td
		end
		if ts > 0 then
			s += w.support * l.support / ts
		end
		if to > 0 then
			s += w.objectives * l.objectives / to
		end
		out[id] = s
	end
	return out
end

local function median(list: { number }): number
	if #list == 0 then
		return 0
	end
	local s = table.clone(list)
	table.sort(s)
	local mid = (#s + 1) / 2
	return (s[math.floor(mid)] + s[math.ceil(mid)]) / 2
end

-- Tiers: "mvp" (top 3), "contributor" (top 50%), "participant" (10% of the median or more), "floor"
-- (took part, below that: the 25% floor). Only heroes with a score above 0 get a tier. Returns the tiers
-- and the ids in rank order.
function BossMath.tiers(Config: any, scores: { [number]: number }): ({ [number]: string }, { number })
	local c = Config.Boss.contribution
	local ranked = {}
	local values = {}
	for id, s in scores do
		if s > 0 then
			table.insert(ranked, id)
			table.insert(values, s)
		end
	end
	table.sort(ranked, function(a, b)
		if scores[a] == scores[b] then
			return a < b
		end
		return scores[a] > scores[b]
	end)
	local med = median(values)
	local top = math.ceil(#ranked * c.contributorTop)
	local out = {}
	for i, id in ranked do
		if i <= c.mvp then
			out[id] = "mvp"
		elseif i <= top then
			out[id] = "contributor"
		elseif scores[id] >= med * c.participantShare then
			out[id] = "participant"
		else
			out[id] = "floor"
		end
	end
	return out, ranked
end

-- (polish pass 16) the tier of a hero who is away (a mission pocket, the HQ) when the fight ends: what they earned
-- before leaving is kept, but one who fought for under contribution.awayMin seconds (from their first point to
-- leaving) is paid as the floor. A hero who is here keeps their tier; no tier stays none.
function BossMath.awayTier(Config: any, tier: string?, away: boolean, foughtFor: number): string?
	if not tier or not away then
		return tier
	end
	if foughtFor < (Config.Boss.contribution.awayMin or 0) then
		return "floor"
	end
	return tier
end

local EARN = {
	mvp = "bossMvp",
	contributor = "bossContributor",
	participant = "bossParticipant",
	floor = "bossParticipant",
}
local DROP = { mvp = "bossMvp", contributor = "bossContributor", participant = "bossParticipant" }
BossMath.EARN = EARN

-- Did a hero with this tier take part? Tiers are strings ("mvp" .. "floor"); anything else (nil, "", a
-- number) is no (2026-11-18 fix: PassService compared the string with 1 and threw out of the reward loop)
function BossMath.tookPart(tier: any): boolean
	return type(tier) == "string" and EARN[tier] ~= nil
end

export type Reward = {
	earn: string, -- the Economy.earn row
	share: number, -- how much of that row is paid
	drops: { string }, -- Loot sources rolled (the MVP also rolls the Contributor pieces)
	style: boolean, -- rolls for the boss's cosmetic
	page: boolean, -- the Rogues File page
	fame: boolean, -- the tier's Fame or Infamy (EconomyService.Earned); a retreat pays none
}

-- What a tier earns. defeated = false: the boss retreated (Credits consolation only, no Fame)
function BossMath.reward(Config: any, tier: string, defeated: boolean): Reward
	local r = Config.Boss.rewards
	if not defeated then
		return {
			earn = EARN[tier],
			share = if tier == "floor" then 0 else r.consolation,
			drops = {},
			style = false,
			page = false,
			fame = false,
		}
	end
	if tier == "floor" then
		return {
			earn = EARN.floor,
			share = Config.Boss.contribution.floor,
			drops = {},
			style = false,
			page = true,
			fame = true,
		}
	end
	local drops = { DROP[tier] }
	if tier == "mvp" then
		table.insert(drops, 1, DROP.contributor)
	end
	return { earn = EARN[tier], share = 1, drops = drops, style = true, page = true, fame = true }
end

-- Does this tier get the boss's cosmetic, and is it the shiny one? (rng: :chance)
function BossMath.styleRoll(Config: any, tier: string, rng: any): (boolean, boolean)
	local r = Config.Boss.rewards
	local chance = r.styleChance[tier] or 0
	if chance <= 0 or not rng:chance(chance) then
		return false, false
	end
	return true, rng:chance(r.shiny)
end

-- A local offset (x right, y up, -z forward) turned by the boss's yaw (Roblox: CFrame.Angles(0, yaw, 0))
-- A new hero's first bosses (boss fights pass, 2026-11-20): a hero newHero.gap or more levels below the boss takes at
-- most newHero.maxHit of its max health from one boss hit (before its own mitigation), so a level 5 to 10 hero in its
-- first 30 minutes dodges, gets hit and keeps fighting a median-level boss instead of spending a third of the fight
-- Downed. Everyone closer to the boss's level takes the hit as it is.
function BossMath.newHeroHit(
	Config: any,
	amount: number,
	heroLevel: number,
	bossLevel: number,
	maxHealth: number
): number
	local N = Config.Boss.newHero
	if not N or bossLevel - heroLevel < N.gap or maxHealth <= 0 then
		return amount
	end
	return math.min(amount, maxHealth * N.maxHit)
end

function BossMath.worldOffset(yaw: number, ox: number, oy: number, oz: number): (number, number, number)
	local c, s = math.cos(yaw), math.sin(yaw)
	return ox * c + oz * s, oy, -ox * s + oz * c
end

return BossMath
