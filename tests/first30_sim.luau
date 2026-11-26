-- The first 30 minutes sim (polish pass 25, 2026-11-26; nate's pillars: the first 30 minutes and retention come first,
-- a rewarding climb with a clear goal, no boring downtime). A pure walk of one new hero, minute by minute, from the
-- prologue's end (tests/onboarding_sim.luau's timeline) to level 15, on the real rules: Progress (levels, the rookie
-- boost, earn), StoryPlan (Act 1 to 3 gates), GuidePlan (what Patch points at), IncidentPlan (templates at the hero's
-- level, crowd rows, breakables on the level curve), ContractPlan (the board's pay, the first five doubled),
-- BossMath and Config.Boss.schedule (the new account's first boss), LootTable and GearMath (drops, item levels, better,
-- upgrades, salvage), AbilityRules (slots, points, rank costs), Config.Move.ranks (move training) and DailyRules (the
-- day's three quests). tests/polish_pass25_test.luau pins it; FIRST30_REPORT=1 prints the timeline.
--
-- The player (a model of play, not a rule): it does what the screen points at next.
-- * a world boss that is up: it goes (the radar diamond, Patch's firstBoss line), at the server's median level
-- * the story: the next mission the Journal pins, when it is open (StoryPlan.state); entered from anywhere (Journal)
-- * the Contract Board from its level: up to `maxAccepted` contracts, while the day's first five pay double
-- * else the nearest incident (two kept round each hero, 60 to 300 studs off)
-- * spending at once: a new slot gets the path's next skill, then ranks on the slotted skills (points and Credits),
--   move training rank 1, a better drop is worn, an unworn piece salvaged and the Dust upgrades the worn piece
-- Fight time: the hero's real kit (starters, learned skills, ranks, worn gear's stats) through tests/balance_sim.luau's
-- fight at UPTIME, against Formulas.enemyHealth at the incident's level (the hero's own: ZoneLevel.at); every robot
-- costs RETARGET s; rescues TRIP s each; finds, chases and fakes as polish pass 22's model.
-- Missions: each story mission's length and longest quiet stretch at a hero's pace (tests/polish_pass8_test.luau,
-- PACE_REPORT=1, solo), plus the trip in and out and its result card.
-- A "moment" is anything new or rewarding (pay, a drop, a level, an unlock, a learned skill, a rank, a first time);
-- a gap is a stretch of more than GAP s with none. Missions count as new content all through (their own quiet
-- stretches are pass 8's and are listed apart).

local BSim = require("./balance_sim")
local Onboarding = require("./onboarding_sim")
local AbilityRules = require("../src/shared/AbilityRules")
local ContractPlan = require("../src/shared/ContractPlan")
local DailyRules = require("../src/shared/DailyRules")
local Formulas = require("../src/shared/Formulas")
local GearMath = require("../src/shared/GearMath")
local GuidePlan = require("../src/shared/GuidePlan")
local IncidentPlan = require("../src/shared/IncidentPlan")
local LootTable = require("../src/shared/LootTable")
local Progress = require("../src/shared/Progress")
local Rng = require("../src/shared/Rng")
local StoryPlan = require("../src/shared/StoryPlan")

local Sim = {}

Sim.GAP = 60
Sim.UPTIME = 0.8
Sim.RETARGET = 1.0
Sim.TRIP = 12
Sim.FIND = 8
Sim.CHASE = 15
Sim.FAKE = 10
Sim.INCIDENT_AWAY = 140 -- studs to the nearer of the two incidents kept round the hero (60 to 300 off)
Sim.BOARD_AWAY = 260 -- studs to the nearest safehouse's board from the street
Sim.SITE_AWAY = 300 -- studs from the board to a contract site (Contracts.board.radius 150 to 450)
Sim.SPEED = 45 -- studs a second across the city: the median of the five picks at rank 0 with the odd stop
Sim.READ = 6 -- a result card, a level-up banner, the POWERS screen: seconds the player spends on it
Sim.MISSION_TRIP = 14 -- the fade into a pocket and out, and the result card
Sim.BOSS_FIGHT = 90 -- a world boss with a crowd (polish pass 20: 67 to 99 s for 2 to 30 heroes)
Sim.BOSS_AWAY = 400 -- studs to its arena
Sim.SERVER_LEVEL = 15 -- the server's median level (the boss's)

-- Each story mission at a hero's pace, solo, hero side: { seconds, longest quiet stretch } (tests/polish_pass8_test
-- PACE_REPORT=1 on this branch)
Sim.MISSIONS = {
	[2] = { 111, 12 }, -- Safehouse
	[3] = { 160, 12 }, -- Framed
	[4] = { 105, 12 }, -- The Copy
	[5] = { 138, 15 }, -- The Signal
	[6] = { 187, 16 }, -- Live
	[7] = { 138, 14 }, -- Most Wanted
	[8] = { 150, 17 }, -- The Line
	[9] = { 185, 35 }, -- The Archive
	[10] = { 171, 17 }, -- The Old Grounds
	[11] = { 137, 13 }, -- Confession
	[12] = { 120, 13 }, -- Stolen Light
	[13] = { 169, 15 }, -- Taken
	[14] = { 127, 7 }, -- Uneasy Truce
	[15] = { 160, 13 }, -- Guardian Protocol
	[16] = { 186, 16 }, -- Hero Hall
	[17] = { 191, 9 }, -- The Core
	[18] = { 172, 35 }, -- Become One
}

-- contracts: the task's own seconds past the trips (fights from the hero's damage are added), hero side first
Sim.CONTRACT_KINDS = { "DroneSweep", "RescueRun", "ShardRecovery", "Escort" }

---------------------------------------------------------------------------
-- The hero's damage
---------------------------------------------------------------------------

local function gearStats(Config: any, worn: { [string]: any }): { [string]: number }
	local G = Config.Gear
	local stats = { Might = 0, Vitality = 0, Focus = 0, Precision = 0, Resolve = 0 }
	local spread = { "Might", "Focus", "Precision", "Vitality" }
	for slot, p in worn do
		local main = G.slots[slot].main
		if main then
			local budget = GearMath.baseBudget(Config, slot, p.tier, p.ilvl)
				* GearMath.upgradeMult(Config, p.up)
			local nb = G.tiers[p.tier].bonus
			local mainPart = if nb > 0 then budget * G.budget.mainShare else budget
			stats[main] += mainPart
			for _, name in spread do
				stats[name] += (budget - mainPart) / #spread
			end
		end
	end
	return stats
end

local dpsCache: { [string]: number } = {}

-- The hero's damage a second on one robot (crowd false) with its learned kit: the best `slots` of the learned skills
function Sim.dps(Config: any, st: any, crowd: boolean?): number
	local slots = AbilityRules.skillSlots(Config, st.level)
	local stats = gearStats(Config, st.worn)
	local key = table.concat({
		st.set,
		st.level,
		math.floor(stats.Might),
		math.floor(stats.Focus),
		math.floor(stats.Precision),
		slots,
		st.rank,
		table.concat(st.learned, ","),
		if crowd then "c" else "s",
	}, "|")
	if dpsCache[key] then
		return dpsCache[key]
	end
	local hero = BSim.hero(Config, st.set, st.level)
	hero.gear = stats
	hero.power = Formulas.power(Config, st.level, stats.Might)
	hero.crit = Formulas.critChance(Config, stats.Precision)
	hero.critMult = 1 + hero.crit * Config.Stats.precision.critBonus
	hero.maxHealth = Formulas.health(Config, st.level, stats.Vitality, hero.classId)
	hero.focus = stats.Focus
	hero.skillRank = st.rank
	hero.superRank = 1
	local _, _, basic = BSim.rows(Config, st.set)
	local rows = {}
	for _, id in st.learned do
		table.insert(rows, Config.Abilities.list[id])
	end
	local best = 0
	-- every pick of up to `slots` learned skills
	local n = #rows
	for mask = 1, 2 ^ n - 1 do
		local pick, count = {}, 0
		for i = 1, n do
			if bit32.btest(mask, 2 ^ (i - 1)) then
				table.insert(pick, rows[i])
				count += 1
			end
		end
		if count == math.min(slots, n) then
			local lo = BSim.withMods(Config, hero, pick, crowd == true)
			local r = BSim.fight(Config, hero, lo, BSim.superOf(Config, hero, crowd == true), basic, {
				crowd = crowd == true,
				seconds = 60,
			})
			best = math.max(best, r.total / 60)
		end
	end
	dpsCache[key] = best
	return best
end

-- A path's starter kit with no gear at a level, over the typical hero's (Sim.typical: Uncommon gear, the best two
-- of every skill): how far a brand new hero sits under the curve the activities were sized on
function Sim.newHeroShare(Config: any, level: number): (number, number, number)
	local shares = {}
	for _, set in Config.Abilities.sets do
		local st = {
			set = set,
			level = level,
			worn = {},
			rank = 1,
			learned = table.clone(Config.Abilities.starter[set] or {}),
		}
		local own = Sim.dps(Config, st)
		local hero = BSim.hero(Config, set, level)
		local typ = BSim.bestDamage(Config, hero, false)
		table.insert(shares, own / typ)
	end
	table.sort(shares)
	return BSim.median(shares), shares[1], shares[#shares]
end

---------------------------------------------------------------------------
-- Incidents (polish pass 22's model at the hero's own damage)
---------------------------------------------------------------------------

local function squadTime(
	Config: any,
	rows: { any },
	level: number,
	d: number,
	each: number?
): (number, number)
	local total, count = 0, 0
	for _, r in rows do
		if Config.Enemies[r.kind] then
			total += Formulas.enemyHealth(Config, r.kind, level) * r.n * (each or 1)
			count += r.n
		end
	end
	return total / d + count * Sim.RETARGET, count
end

local function fakeHp(Config: any, row: any, level: number): number
	local suit = Config.Incidents.dress[row.dress[1]].suit
	return Formulas.enemyHealth(Config, suit, level) * (row.hpMult or 1)
end

-- One incident step's seconds alone, and the robots beaten in it
function Sim.incStep(Config: any, step: any, level: number, d: number, prev: any?): (number, number)
	local IC = Config.Incidents
	local k = step.kind
	local lone = function(kind: string): number
		return IncidentPlan.singleMult(IC, kind)
	end
	if k == "defeat" and step.def.keep then
		local row = prev and prev.def
		return if row then fakeHp(Config, row, level) * 0.5 * lone("unmask") / d else 0, 1
	elseif k == "defeat" or k == "nest" then
		local t, n = squadTime(Config, step.spawn or {}, level, d)
		return t + (if k == "nest" then 6 else 0), n
	elseif k == "leader" then
		return Formulas.enemyHealth(Config, step.leader, level) * lone("leader") / d + 3, 1
	elseif k == "find" then
		local t, n = squadTime(Config, step.spawn, level, d, lone("find"))
		return Sim.FIND + t, n
	elseif k == "tug" or k == "convoy" then
		local t, n = squadTime(Config, step.spawn, level, d, lone(k))
		return t + 4, n
	elseif k == "barrage" then
		local row = step.def
		local t, n = squadTime(Config, step.spawn, level, d, lone("barrage"))
		return math.min(row.blocks * row.every, t + 4), n
	elseif k == "rescue" then
		return step.need * Sim.TRIP, 0
	elseif k == "hold" then
		return step.need / IncidentPlan.holdRate(IC, 1), 0
	elseif k == "object" then
		return IncidentPlan.targetHp(Config, IC, step.def.hits, level) / d + 2, 0
	elseif k == "runner" then
		local lead = IC.single and IC.single.runner and IC.single.runner.lead or 0
		return Sim.CHASE + lead / 2 + Formulas.enemyHealth(Config, step.def.enemy, level) * lone("runner") / d,
			1
	elseif k == "unmask" then
		return Sim.FAKE + fakeHp(Config, step.def, level) * 0.5 * lone("unmask") / d, 0
	end
	return 5, 0
end

-- The templates a hero of this side can get at a level
function Sim.templates(Config: any, level: number, side: string): { string }
	local out = {}
	for _, tid in Config.Incidents.order do
		local t = Config.Incidents.templates[tid]
		local s = t.side or "hero"
		if (s == "both" or s == side) and IncidentPlan.available(Config.Incidents, Config, tid, level) then
			table.insert(out, tid)
		end
	end
	return out
end

-- One incident alone: seconds, rescues, robots beaten, its time limit
function Sim.incident(Config: any, tid: string, level: number, side: string, d: number, seed: number): any
	local inc =
		IncidentPlan.new(Config.Incidents, Rng.new(seed), tid, level, 0, { config = Config, side = side })
	local t, rescues, robots, steps = 0, 0, 0, {}
	for i, step in inc.steps do
		local s, n = Sim.incStep(Config, step, level, d, inc.steps[i - 1])
		t += s + (if i > 1 then 4 else 0)
		robots += n
		table.insert(steps, { kind = step.kind, t = s })
		if step.kind == "rescue" then
			rescues += step.need
		end
	end
	return {
		t = t,
		rescues = rescues,
		robots = robots,
		limit = Config.Incidents.templates[tid].time,
		steps = steps,
	}
end

---------------------------------------------------------------------------
-- The walk
---------------------------------------------------------------------------

export type Moment = { t: number, kind: string, text: string, level: number }

local function fmt(t: number): string
	return string.format("%2d:%02d", math.floor(t / 60), math.floor(t % 60))
end
Sim.fmt = fmt

-- opts: side ("hero"), set ("Volt"), seed, stopLevel (15), maxMinutes (240), speed, serverLevel, noBoss
-- (polish pass 29) stopStory: walk on past stopLevel until every story mission that is out is cleared (Act 3's end);
-- the result's `missions` ([num] = { t, level } when each was entered) and `waits` ([num] = seconds the hero stood at
-- that mission's level gate with nothing else of the story to play)
function Sim.run(Config: any, opts: any?): any
	local o = opts or {}
	local side = o.side or "hero"
	local set = o.set or Config.Abilities.defaultLoadout.set
	local speed = o.speed or Sim.SPEED
	local rng = Rng.new(o.seed or 25)
	local stopLevel = o.stopLevel or 15
	local tl = Onboarding.timeline(Config, side)
	local join = tl.ends -- seconds from joining to the prologue's end
	local A = Config.Abilities
	local st = {
		set = set,
		level = 1,
		xp = 0,
		credits = Config.Economy.start.credits,
		dust = Config.Economy.start.dust,
		bonusPoints = 0,
		worn = {} :: { [string]: any },
		rank = 1,
		ranks = {} :: { [string]: number },
		learned = table.clone(A.starter[set] or A.defaultLoadout.skills),
		moveRank = 0,
		story = { missions = 0, choices = {}, opening = 0 },
		dayContracts = 0,
		bossesJoined = 0,
		incidents = 0,
	}
	for _, id in st.learned do
		st.ranks[id] = 1
	end
	local t = 0
	local moments: { Moment } = {}
	local spans: { any } = {} -- { t0, t1, kind, what }
	local firsts: { [string]: number } = {}
	local levelAt: { [number]: number } = {}
	local quiet: { any } = {} -- missions' own longest quiet stretches
	local drops: { any } = {}
	local shares: { any } = {} -- the hero's damage over the typical hero's at each level up
	local function moment(kind: string, text: string)
		table.insert(moments, { t = t, kind = kind, text = text, level = st.level })
		if not firsts[kind] then
			firsts[kind] = t
		end
	end
	local function span(kind: string, dur: number, what: string)
		table.insert(spans, { t0 = t, t1 = t + dur, kind = kind, what = what })
		t += dur
	end

	-- the story bits (StoryPlan.cleared reads the save's missions bits)
	local story: any = { missions = 0, choices = {}, rep = {}, opening = 1 }
	StoryPlan.clear(story, 1)
	st.story = story

	local function gainRenown(amount: number, exact: boolean?, payLevel: number?)
		local before = st.level
		local amt = if exact then amount else amount * Progress.rookie(Config, st.level, payLevel)
		st.level, st.xp = Progress.addRenown(Config, st.level, st.xp, amt)
		for L = before + 1, st.level do
			levelAt[L] = levelAt[L] or t
		end
		if st.level > before then
			table.insert(
				shares,
				{ t = t, level = st.level, share = Sim.dps(Config, st) / BSim.typical(Config, st.level) }
			)
			local u = Progress.unlocksBetween(Config, before, st.level)
			moment("level", string.format("LEVEL %d%s", st.level, if u then " (" .. u .. ")" else ""))
			local m = GuidePlan.unlockAt(Config, story, st.level, before)
			if m then
				moment("guide", "Patch: " .. Config.Story.missions[m].name .. " is open")
			end
		end
	end
	local function pay(what: string, credits: number, renown: number, payLevel: number?)
		st.credits += credits
		moment("pay", string.format("%s +%d Cr +%d Renown", what, credits, renown))
		gainRenown(renown, false, payLevel)
	end

	-- the prologue's rewards: its level exactly and the skill point
	gainRenown(Progress.totalTo(Config, Config.Story.opening.reward.level), true)
	st.bonusPoints += Config.Story.missions[1].skillPoints or Config.Story.opening.reward.skillPoints or 0
	moments = {}
	levelAt = { [2] = 0, [3] = 0 }

	-- the day's login reward (day 1 of the streak, claimed from its card once the prologue is over)
	if Config.Daily.on and not o.noLogin then
		for _, it in Config.Daily.track[1] do
			if it.kind == "credits" then
				st.credits += it.n
				moment("pay", string.format("Daily login day 1 +%d Cr", it.n))
			elseif it.kind == "dust" then
				st.dust += it.n
			end
		end
	end

	-- the day's quests (picked at the level the hero logs in on)
	local daily = {}
	for _, id in DailyRules.picks(Config, 20000, st.level) do
		for _, q in Config.Daily.quests do
			if q.id == id then
				table.insert(daily, { q = q, n = 0, done = false })
			end
		end
	end
	local function dailyCount(key: string, n: number)
		for _, d in daily do
			if not d.done and d.q.key == key then
				d.n += n
				if d.n >= d.q.n then
					d.done = true
					local c, r = DailyRules.questPay(Config, d.q, st.level)
					pay("Daily quest " .. d.q.text, c, r)
				end
			end
		end
	end

	-- spending: what a player does on the POWERS and GEAR screens after a reward
	local function pointsLeft(): number
		return AbilityRules.pointsEarned(Config, st.level, st.bonusPoints)
			- AbilityRules.pointsSpent(Config, st.ranks, set)
	end
	local skills = BSim.rows(Config, set)
	local function spend()
		-- a new slot: learn the path's next skill (its list order)
		local slots = AbilityRules.skillSlots(Config, st.level)
		while #st.learned < slots do
			local nextId
			for _, r in skills do
				if not st.ranks[r.id] then
					nextId = r.id
					break
				end
			end
			if not nextId then
				break
			end
			local pts, cr = AbilityRules.rankCost(Config, nextId, 1)
			if pointsLeft() < pts or st.credits < cr then
				break
			end
			st.credits -= cr
			st.ranks[nextId] = 1
			table.insert(st.learned, nextId)
			local sum = 0
			for _, id in st.learned do
				sum += st.ranks[id]
			end
			st.rank = math.floor(sum / #st.learned)
			moment("learn", "Learned " .. A.list[nextId].name)
		end
		-- move training rank 1 (and on) when its level and Credits allow
		local M = Config.Move.ranks
		local nr = st.moveRank + 1
		if M.levels[nr] and st.level >= M.levels[nr] and st.credits >= M.costs[nr] then
			st.credits -= M.costs[nr]
			st.moveRank = nr
			moment("move", "Move training rank " .. nr)
		end
		-- ranks: one skill at a time, the lowest first (the sim's fight reads the mean rank for every skill)
		while true do
			local pick, low = nil, math.huge
			for _, id in st.learned do
				if st.ranks[id] < low then
					pick, low = id, st.ranks[id]
				end
			end
			if not pick or low >= 5 then
				break
			end
			local p, c = AbilityRules.rankCost(Config, pick, low + 1)
			if pointsLeft() < p or st.credits < c then
				break
			end
			st.credits -= c
			st.ranks[pick] = low + 1
			moment("rank", string.format("%s to rank %d", A.list[pick].name, low + 1))
			local sum = 0
			for _, id in st.learned do
				sum += st.ranks[id]
			end
			st.rank = math.floor(sum / #st.learned)
		end
		-- the Dust into the worn piece with the cheapest next upgrade
		while true do
			local best, cost = nil, math.huge
			for _, p in st.worn do
				local c = GearMath.upgradeCost(
					Config,
					{ up = p.up, tier = table.find(Config.Gear.tierOrder, p.tier) }
				)
				if c and c < cost then
					best, cost = p, c
				end
			end
			if not best or st.dust < cost then
				break
			end
			st.dust -= cost
			best.up += 1
			moment("upgrade", string.format("Upgraded %s to +%d", best.slot, best.up))
		end
	end

	local function grant(source: string, zone: number)
		local tiers =
			LootTable.roll(Config, rng, source, { level = st.level, pity = { epic = 0, legendary = 0 } })
		for _, tier in tiers do
			local slot = Config.Gear.slotOrder[rng:int(1, #Config.Gear.slotOrder)]
			local base = GearMath.dropLevel(Config, zone, st.level)
			local ilvl = math.clamp(base + rng:int(-Config.Gear.ilvlSpread, Config.Gear.ilvlSpread), 1, 52)
			local p = { slot = slot, tier = tier, ilvl = ilvl, up = 0 }
			local worn = st.worn[slot]
			local b = GearMath.baseBudget(Config, slot, tier, ilvl)
			local better = ilvl <= st.level + Config.Gear.equipSlack
				and (
					not worn
					or (
						if Config.Gear.slots[slot].main
							then b
								> GearMath.baseBudget(Config, slot, worn.tier, worn.ilvl)
									* GearMath.upgradeMult(Config, worn.up)
							else table.find(Config.Gear.tierOrder, tier) > table.find(
								Config.Gear.tierOrder,
								worn.tier
							)
					)
				)
			table.insert(
				drops,
				{ t = t, tier = tier, slot = slot, ilvl = ilvl, better = better, source = source }
			)
			moment(
				"gear",
				string.format("%s %s ilvl %d%s", tier, slot, ilvl, if better then " (BETTER, worn)" else "")
			)
			local out = p
			if better then
				out = worn
				st.worn[slot] = p
			end
			if out then
				local d = GearMath.salvageValue(
					Config,
					{ tier = table.find(Config.Gear.tierOrder, out.tier), ilvl = out.ilvl }
				)
				st.dust += d
			end
		end
	end

	local function travel(studs: number, what: string)
		span("travel", studs / speed, what)
	end

	-- the boss clock (a new account: one within firstClamp of being out of the prologue, polish pass 25; before, of
	-- joining: o.promiseFromJoin; BossService re-clamps at each result while the hero has never fought one)
	local S = Config.Boss.schedule
	local bossAt = if o.promiseFromJoin then math.min(S.firstAfterBoot, S.firstClamp) - join else S.firstClamp
	local function bossUp(): boolean
		return not o.noBoss and t >= bossAt and t <= bossAt + S.landing + Sim.BOSS_FIGHT
	end
	local function bossPassed()
		-- over before the hero got there (or still in the prologue): the next, re-clamped while it has never fought one
		while not o.noBoss and t > bossAt + S.landing + Sim.BOSS_FIGHT do
			local nextIn = if st.bossesJoined == 0
				then math.min(S.firstClamp, S.every[1])
				else (S.every[1] + S.every[2]) / 2
			bossAt = bossAt + S.landing + Sim.BOSS_FIGHT + S.resultTime + nextIn
		end
	end
	if not o.noBoss and bossAt < 0 then
		moments[#moments + 1] =
			{ t = bossAt, kind = "missed", text = "World boss landed during the prologue", level = st.level }
	end

	local maxT = (o.maxMinutes or 240) * 60
	local contractsActive = 0
	local function pickTid(): string
		local list = Sim.templates(Config, st.level, side)
		return list[rng:int(1, #list)]
	end
	local slots = { { tid = pickTid(), born = 2 }, { tid = pickTid(), born = 3.5 } }
	local fails = 0
	local owed = 0
	local gated: { [number]: number } = {}
	local entered: { [number]: { t: number, level: number } } = {}
	local incidentLog = {}
	while
		(st.level < stopLevel or (o.stopStory and StoryPlan.nextMission(Config, story) ~= nil))
		and t < maxT
	do
		bossPassed()
		spend()
		local nextNum = StoryPlan.nextMission(Config, story)
		local nextState = nextNum and StoryPlan.state(Config, story, st.level, nextNum)
		if nextNum and nextState == "level" and not gated[nextNum] then
			gated[nextNum] = t
			moment(
				"gate",
				string.format(
					"Mission %d: %s waits for level %d (hero %d)",
					nextNum,
					Config.Story.missions[nextNum].name,
					Config.Story.missions[nextNum].minLevel,
					st.level
				)
			)
		end
		if bossUp() then
			-- the world boss
			local lead = math.max(0, bossAt + S.landing - t)
			travel(Sim.BOSS_AWAY, "to the world boss")
			if lead > 0 then
				span("wait", math.max(0, lead - Sim.BOSS_AWAY / speed), "waiting for the boss to land")
			end
			local left = bossAt + S.landing + Sim.BOSS_FIGHT - t
			span("boss", math.max(20, left), "world boss fight")
			st.bossesJoined += 1
			local c, r = Progress.earn(Config, "bossParticipant", o.serverLevel or Sim.SERVER_LEVEL, {})
			moment("boss", "World boss down")
			pay("World boss (participant)", c, r, o.serverLevel or Sim.SERVER_LEVEL)
			grant("bossParticipant", o.serverLevel or Sim.SERVER_LEVEL)
			dailyCount("boss", 1)
			span("read", Sim.READ, "boss result card")
		elseif nextNum and nextState == "open" and Sim.MISSIONS[nextNum] and owed <= 0 then
			local m = Config.Story.missions[nextNum]
			local len, q = Sim.MISSIONS[nextNum][1], Sim.MISSIONS[nextNum][2]
			moment("mission", "Mission " .. nextNum .. ": " .. m.name)
			entered[nextNum] = { t = t, level = st.level }
			table.insert(quiet, { num = nextNum, quiet = q })
			span("mission", Sim.MISSION_TRIP + len, m.name)
			local c, r = Progress.earn(Config, "mission", math.max(st.level, m.minLevel), {})
			pay(m.name .. " clear", c, r)
			if m.renown then
				st.credits += 0
				moment("pay", string.format("%s first clear +%d Renown", m.name, m.renown))
				gainRenown(m.renown)
			end
			if m.loot then
				grant(m.loot, st.level)
			end
			if m.skillPoints then
				st.bonusPoints += m.skillPoints
				moment("points", "+" .. m.skillPoints .. " skill point")
			end
			StoryPlan.clear(story, nextNum)
			for _, x in slots do -- the pocket is far away: both incidents were replaced
				x.born = t + 2
				x.tid = pickTid()
			end
			owed = o.between or 0 -- (a mixed player) the incidents it clears on the way out before the next mission
			span("read", Sim.READ, "mission result card")
		elseif
			st.level >= Config.Contracts.board.minLevel
			and st.dayContracts < Config.Economy.bonus.firstContracts
			and not o.noContracts
		then
			-- a trip to the board, then its contracts back to back (up to maxAccepted at once)
			if contractsActive == 0 then
				travel(Sim.BOARD_AWAY, "to the Contract Board")
				if not firsts.board then
					moment("board", "First Contract Board")
				end
				contractsActive = math.min(
					Config.Contracts.board.maxAccepted,
					Config.Economy.bonus.firstContracts - st.dayContracts
				)
			end
			local kind = Sim.CONTRACT_KINDS[(st.dayContracts % #Sim.CONTRACT_KINDS) + 1]
			travel(Sim.SITE_AWAY, "to a contract site")
			local d = Sim.dps(Config, st) * Sim.UPTIME
			local task = 0
			if kind == "DroneSweep" then
				local f = squadTime(Config, { { kind = "SparkDrone", n = 3 } }, st.level, d)
				task = 3 * f + 2 * 120 / speed
			elseif kind == "RescueRun" then
				task = 5 * (6 + 120 / (speed * 0.8))
			elseif kind == "ShardRecovery" then
				task = 3 * 20
			else
				local f = squadTime(Config, { { kind = "BurglarBot", n = 3 } }, st.level, d)
				task = 600 / Config.Contracts.types.Escort.speed + 2 * f
			end
			span("contract", task, Config.Contracts.types[kind].name)
			local c, r = ContractPlan.pay(Config, kind, st.level, st.dayContracts)
			st.dayContracts += 1
			contractsActive -= 1
			pay("Contract " .. Config.Contracts.types[kind].name, c, r)
			grant("contract", st.level)
			dailyCount("contract", 1)
		else
			-- the nearer of the two incidents kept round the hero (a coin flip): each spawned when the last one in
			-- its place ended; its clock ran from its spawn while the hero was busy (a contract, the boss, the other
			-- incident) unless Incidents.spawner.clock holds it for a hero (up to clock.wait)
			local SP = Config.Incidents.spawner
			local refill = (SP.refill[1] + SP.refill[2]) / 2
			local held = SP.clock
			for _, sl in slots do
				local limit = Config.Incidents.templates[sl.tid].time
				local runs = if held then sl.born + held.wait else sl.born
				while runs + limit < t do -- ran out unseen: replaced
					sl.born = runs + limit + refill
					sl.tid = pickTid()
					limit = Config.Incidents.templates[sl.tid].time
					runs = if held then sl.born + held.wait else sl.born
				end
			end
			local sl = slots[rng:int(1, 2)]
			local tid = sl.tid
			local spawned = sl.born
			travel(Sim.INCIDENT_AWAY, "to an incident")
			local d = Sim.dps(Config, st) * Sim.UPTIME
			local inc = Sim.incident(Config, tid, st.level, side, d, rng:int(1, 1e6))
			local used = math.max(0, t - (if held then math.max(spawned + held.wait, t) else spawned))
			local left = inc.limit - used
			st.incidents += 1
			if inc.t > left then
				span("incident", math.max(0, left), tid .. " (ran out)")
				fails += 1
				moment(
					"failed",
					string.format("Incident %s ran out (%.0f s of %d left on arrival)", tid, left, inc.limit)
				)
			else
				span("incident", inc.t, tid)
				if not firsts.first then
					moment("first", "First incident: " .. tid)
				end
				local c, r = Progress.earn(Config, "incident", st.level, {})
				local rc, rr = Progress.earn(Config, "rescue", st.level, {})
				pay("Incident " .. tid, c + rc * inc.rescues, r + rr * inc.rescues)
				grant("incident", st.level)
				dailyCount("incident", 1)
				dailyCount("rescue", inc.rescues)
				dailyCount("kill", inc.robots)
			end
			table.insert(
				incidentLog,
				{ tid = tid, t = inc.t, limit = inc.limit, left = left, level = st.level }
			)
			owed -= 1
			sl.born = t + refill
			sl.tid = pickTid()
		end
	end

	-- gaps: stretches with no moment, missions counting as new content all through
	for i, m in moments do
		(m :: any).i = i
	end
	table.sort(moments, function(a: any, b: any)
		return if a.t == b.t then a.i < b.i else a.t < b.t
	end)
	local marks = {}
	for _, m in moments do
		if m.t >= 0 and m.kind ~= "failed" then
			table.insert(marks, m.t)
		end
	end
	for _, s in spans do
		if s.kind == "mission" or s.kind == "boss" then
			for x = s.t0, s.t1, 20 do
				table.insert(marks, x)
			end
		end
	end
	table.sort(marks)
	local gaps = {}
	local prev = 0
	for _, x in marks do
		if x - prev > Sim.GAP then
			local what = {}
			for _, s in spans do
				if s.t1 > prev and s.t0 < x then
					what[s.what] = (what[s.what] or 0) + math.min(s.t1, x) - math.max(s.t0, prev)
				end
			end
			local parts = {}
			for k, v in what do
				table.insert(parts, string.format("%s %.0f s", k, v))
			end
			table.sort(parts)
			table.insert(gaps, { t0 = prev, t1 = x, len = x - prev, what = table.concat(parts, ", ") })
		end
		prev = x
	end
	local dead = 0
	for _, s in spans do
		if s.kind == "travel" or s.kind == "wait" then
			dead = math.max(dead, s.t1 - s.t0)
		end
	end
	local longest = 0
	for _, g in gaps do
		longest = math.max(longest, g.len)
	end
	local waits = {}
	for num, at in gated do
		if entered[num] then
			waits[num] = entered[num].t - at
		end
	end
	return {
		join = join,
		levelAt = levelAt,
		missions = entered,
		waits = waits,
		moments = moments,
		spans = spans,
		gaps = gaps,
		longestGap = longest,
		longestDead = dead,
		firsts = firsts,
		drops = drops,
		quiet = quiet,
		fails = fails,
		shares = shares,
		gated = gated,
		incidents = incidentLog,
		final = st,
		t = t,
	}
end

-- The printed timeline (FIRST30_REPORT=1)
function Sim.report(_Config: any, r: any, title: string?): { string }
	local out = {}
	local function add(s: string)
		table.insert(out, s)
	end
	add(
		string.format(
			"== %s (prologue ends %s after joining; times below from its end) ==",
			title or "",
			fmt(r.join)
		)
	)
	for _, m in r.moments do
		if m.kind ~= "pay" or string.find(m.text, "first clear") then
			add(string.format("%s  L%-2d %-8s %s", fmt(math.max(0, m.t)), m.level, m.kind, m.text))
		end
	end
	local L = {}
	for _, lv in { 2, 3, 4, 5, 6, 8, 10, 12, 15 } do
		table.insert(L, string.format("L%d %s", lv, if r.levelAt[lv] then fmt(r.levelAt[lv]) else "-"))
	end
	add("levels: " .. table.concat(L, "  "))
	add(
		string.format(
			"first gear %s, first upgrade %s, first learned skill %s, first rank %s, first move rank %s",
			if r.firsts.gear then fmt(r.firsts.gear) else "-",
			if r.firsts.upgrade then fmt(r.firsts.upgrade) else "-",
			if r.firsts.learn then fmt(r.firsts.learn) else "-",
			if r.firsts.rank then fmt(r.firsts.rank) else "-",
			if r.firsts.move then fmt(r.firsts.move) else "-"
		)
	)
	add(
		string.format(
			"gaps over %d s: %d (longest %.0f s); longest dead stretch %.0f s",
			Sim.GAP,
			#r.gaps,
			r.longestGap,
			r.longestDead
		)
	)
	for _, g in r.gaps do
		add(string.format("  gap %s-%s %.0f s: %s", fmt(g.t0), fmt(g.t1), g.len, g.what))
	end
	local sh = {}
	for _, x in r.shares do
		table.insert(sh, string.format("L%d %.2f", x.level, x.share))
	end
	add("damage over the typical hero's at each level up: " .. table.concat(sh, " "))
	if #r.incidents > 0 then
		local sum, worst, n, short = 0, 0, #r.incidents, math.huge
		for _, x in r.incidents do
			sum += x.t
			worst = math.max(worst, x.t / x.limit)
			short = math.min(short, x.left / x.limit)
		end
		add(
			string.format(
				"incidents: %d, %.0f s each on average, the slowest %.0f%% of its limit, the least time left on arrival %.0f%%, %d ran out",
				n,
				sum / n,
				worst * 100,
				short * 100,
				r.fails
			)
		)
	end
	local buys, last, longest, at = { learn = true, rank = true, move = true }, 0, 0, 0
	for _, m in r.moments do
		if buys[m.kind] then
			if m.t - last > longest then
				longest, at = m.t - last, last
			end
			last = m.t
		end
	end
	if r.t - last > longest then
		longest, at = r.t - last, last
	end
	add(
		string.format(
			"longest stretch with nothing bought (a skill, a rank, move training): %.0f s from %s",
			longest,
			fmt(at)
		)
	)
	add(
		string.format(
			"at the end: level %d, %d Credits, %d Dust",
			r.final.level,
			r.final.credits,
			r.final.dust
		)
	)
	return out
end

return Sim
