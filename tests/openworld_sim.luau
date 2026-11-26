-- The open-world sim (polish pass 34, 2026-11-26; nate's pillars: no boring downtime, variety, an alive world, every
-- action satisfying, social reasons to play together, mobile players). A pure walk of one hero (or a squad of 3 who
-- move together) through 30 minutes of open-world play between missions at a level, on the real rules: IncidentPlan
-- (templates at the level and side, the pick and its avoid list, crowd rows, breakables on the level curve, medals),
-- EventPlan (the scheduler, crowd rows, pay), ContractPlan (the board's offers, pay, the first five doubled, the helper
-- share), Progress (earn rows and the scale) and Config.Deep (caches and the Sunken Line). tests/polish_pass34_test.luau
-- pins it; OPENWORLD_REPORT=1 prints the tables.
--
-- The player (a model of play, not a rule):
-- * an event that starts is joined once the activity in hand ends, if it can still be reached and finished
-- * policy "incidents": else the nearest incident (each hero keeps 2 within 60 to 300 studs; a cleared one comes back
--   3 to 10 s later, Incidents.spawner); "contracts": else the Contract Board (3 at a time, the first offers not taken,
--   taken to their sites and back); "mixed": a contract, then 2 incidents, and so on
-- * a squad of 3 moves as one: 6 incidents round it (2 each), every clear pays each hero, a contract is the leader's
--   (its helpers paid the helper share when they hit its robots; pass 34: squadmates near the owner too)
-- Fight time: the typical hero's damage a second (tests/balance_sim.luau Sim.typical) x UPTIME split over the heroes;
-- every robot costs RETARGET s; rescues TRIP s; a hidden Mimic FIND s (it showed itself at once before pass 34);
-- chases CHASE s; a fake FAKE s. Travel at SPEED studs a second. Pay without bonuses or the rookie boost.

local BSim = require("./balance_sim")
local IncidentPlan = require("../src/shared/IncidentPlan")
local EventPlan = require("../src/shared/EventPlan")
local ContractPlan = require("../src/shared/ContractPlan")
local Progress = require("../src/shared/Progress")
local Formulas = require("../src/shared/Formulas")
local Rng = require("../src/shared/Rng")

local OW = {}

OW.LEVELS = { 5, 20, 40 }
OW.MINUTES = 30
OW.SPEED = 45
OW.SWIM = 45
OW.UPTIME = 0.8
OW.RETARGET = 1.0
OW.TRIP = 12
OW.BOAT = 14 -- a rescue event's trip to its boats
OW.FIND = 8
OW.CHASE = 15
OW.FAKE = 10
OW.EVENT_AWAY = { 300, 1400 } -- studs to an event's spot from wherever the hero is
OW.FAST = 22 -- the longest trip to an event with a beacon hop (the hop's 3 s and the flight on from the beacon)
OW.PLAY = { 1, 2.2 } -- a real clear over the model's clean one (for medals only): a tidy hero 1x, a slow or new one 2.2x
OW.BOARD_AWAY = 260 -- studs from the street to the nearest safehouse's board
OW.SITE = 300 -- the board to a contract's site (Contracts.board.radius 150 to 450)
OW.HOP = 150 -- between a contract's sites (80 apart at least, inside the ring)
OW.READ = 3 -- a stamp or a result toast: seconds before the player moves on
OW.AREAS = {
	downtown = { street = true, any = true, tower = true, sign = true, roof = true, nest = true, tram = true },
	outskirts = { street = true, any = true, roof = true, nest = true },
}

local dpsCache: { [number]: number } = {}
function OW.dps(Config: any, level: number): number
	local d = dpsCache[level]
	if not d then
		d = (BSim.typical(Config, level)) * OW.UPTIME
		dpsCache[level] = d
	end
	return d
end

---------------------------------------------------------------------------
-- Activity lengths (n heroes, the typical hero's damage)
---------------------------------------------------------------------------

local function ready(Config: any, kind: string, level: number): boolean
	return Config.Enemies[kind] ~= nil and IncidentPlan.kindReady(Config, kind, level)
end

local function kindAt(Config: any, row: { any }, level: number): string
	if ready(Config, row[1], level) then
		return row[1]
	end
	local fb = row[3]
	if type(fb) == "string" and ready(Config, fb, level) then
		return fb
	end
	return "BurglarBot"
end

local function squadTime(
	Config: any,
	rows: { any },
	level: number,
	n: number,
	each: number?
): (number, number)
	local d = OW.dps(Config, level)
	local total, count = 0, 0
	for _, r in rows do
		if Config.Enemies[r.kind] then
			total += Formulas.enemyHealth(Config, r.kind, level) * r.n * (each or 1)
			count += r.n
		end
	end
	return total / (n * d) + count * OW.RETARGET / n, count
end

-- event and contract rows { kind, n, fallback? } at a level, as spawn rows
local function evRows(Config: any, list: { any }, level: number, n: number, crowd: boolean): { any }
	local out = {}
	for _, row in list do
		local k = kindAt(Config, row, level)
		local c = if crowd then EventPlan.crowdN(Config.Events, row[2], n) else row[2]
		table.insert(out, { kind = k, n = c })
	end
	return out
end

local function lone(IC: any, kind: string, n: number): number
	local m = IncidentPlan.singleMult(IC, kind)
	if IC.crowd and IC.crowd.single then
		m *= IncidentPlan.crowdMult(IC.crowd, n, IC.crowd.single)
	end
	return m
end

local function fakeHp(Config: any, row: any, level: number): number
	local suit = Config.Incidents.dress[row.dress[1]].suit
	return Formulas.enemyHealth(Config, suit, level) * (row.hpMult or 1)
end

-- (pass 34) does a site Mimic alone hide (Config.Enemies.Mimic.disguise.lone)? Before, it showed itself at once
function OW.mimicHides(Config: any): boolean
	local m = Config.Enemies.Mimic
	return m ~= nil and m.disguise ~= nil and m.disguise.lone ~= nil
end

-- One incident step's seconds for n heroes (polish pass 22's model)
function OW.incStep(Config: any, step: any, level: number, n: number, prev: any?): number
	local IC = Config.Incidents
	local k = step.kind
	local d = OW.dps(Config, level)
	if k == "defeat" and step.def.keep then
		local row = prev and prev.def
		return if row then fakeHp(Config, row, level) * 0.5 * lone(IC, "unmask", n) / (n * d) else 0
	elseif k == "defeat" or k == "nest" then
		local rows = table.clone(step.spawn or {})
		local base = 0
		for _, r in rows do
			base += r.n
		end
		for _, r in IncidentPlan.crowdRows(rows, IncidentPlan.crowdNeed(IC, base, n) - base) do
			table.insert(rows, r)
		end
		return (squadTime(Config, rows, level, n)) + (if k == "nest" then 6 else 0)
	elseif k == "leader" then
		return Formulas.enemyHealth(Config, step.leader, level) * lone(IC, "leader", n) / (n * d) + 3
	elseif k == "find" then
		local find = if OW.mimicHides(Config) then OW.FIND / math.min(n, 3) else 0
		return find + (squadTime(Config, step.spawn, level, n, lone(IC, "find", n)))
	elseif k == "tug" or k == "convoy" then
		return (squadTime(Config, step.spawn, level, n, lone(IC, k, n))) + 4
	elseif k == "barrage" then
		local row = step.def
		return math.min(
			row.blocks * row.every,
			(squadTime(Config, step.spawn, level, n, lone(IC, "barrage", n))) + 4
		)
	elseif k == "rescue" then
		return math.ceil(IncidentPlan.crowdCitizens(IC, step.need, n) / n) * OW.TRIP
	elseif k == "hold" then
		return step.need / IncidentPlan.holdRate(IC, n)
	elseif k == "object" then
		local hp = IncidentPlan.targetHp(Config, IC, step.def.hits, level)
			* IncidentPlan.crowdMult(IC.crowd, n, IC.crowd.objects)
		return hp / (n * d) + 2
	elseif k == "runner" then
		local lead = IC.single and IC.single.runner and IC.single.runner.lead or 0
		return OW.CHASE / math.min(n, 2)
			+ lead / 2
			+ Formulas.enemyHealth(Config, step.def.enemy, level) * lone(IC, "runner", n) / (n * d)
	elseif k == "unmask" then
		return OW.FAKE / math.min(n, 2)
			+ fakeHp(Config, step.def, level) * 0.5 * lone(IC, "unmask", n) / (n * d)
	end
	return 5
end

-- One incident: seconds, rescues (all heroes'), its time limit, its plan
function OW.incident(Config: any, tid: string, level: number, n: number, side: string, seed: number): any
	local IC = Config.Incidents
	local inc = IncidentPlan.new(IC, Rng.new(seed), tid, level, 0, { config = Config, side = side })
	local t, rescues = 0, 0
	for i, step in inc.steps do
		t += OW.incStep(Config, step, level, n, inc.steps[i - 1]) + (if i > 1 then 4 else 0)
		if step.kind == "rescue" then
			rescues += IncidentPlan.crowdCitizens(IC, step.need, n)
		end
	end
	return { t = t, rescues = rescues, limit = inc.deadline - inc.started, plan = inc }
end

-- The incident templates a hero of `side` can get at a level in an area
function OW.templates(Config: any, level: number, side: string, area: string?): { string }
	return IncidentPlan.choices(Config.Incidents, side, OW.AREAS[area or "downtown"], false, Config, level)
end

-- One event's seconds for n heroes (pass 21 and 22's models), or nil when the model has none
function OW.eventTime(Config: any, id: string, level: number, n: number): number
	local EC = Config.Events
	local def = EC.events[id]
	local d = OW.dps(Config, level)
	local g = def.goal
	local crowdObj = 1 + EC.crowd.objects * (math.clamp(n, 1, EC.crowd.cap) - 1)
	if g == "robots" then
		local t = 0
		local rows = evRows(Config, def.waves, level, n, true)
		for i, r in rows do
			local k = (squadTime(Config, { r }, level, n))
			t += if i < #rows then math.max(EC.crowd.earlyGap, k) else k
		end
		return t
	elseif g == "hold" then
		return def.hold / IncidentPlan.holdRate(Config.Incidents, n) + 5
	elseif g == "rescue" then
		return math.ceil(EventPlan.crowdCount(EC, def, n) / n) * OW.BOAT
	elseif g == "train" or g == "object" or g == "float" then
		return IncidentPlan.targetHp(Config, EC, def.hits, level) * crowdObj / (n * d)
			+ 3
			+ (if g == "object" then 0 else 5)
	elseif g == "generators" then
		local guards = evRows(Config, EventPlan.guardRows(def), level, n, true)
		local per = (squadTime(Config, guards, level, n))
			+ def.hold / IncidentPlan.holdRate(Config.Incidents, n)
		return def.generators * per + (def.generators - 1) * 120 / OW.SPEED
	elseif g == "objects" then
		local guards = evRows(Config, EventPlan.guardRows(def), level, n, true)
		local clamp = IncidentPlan.targetHp(Config, EC, def.hits, level) * crowdObj / (n * d)
		return def.objects * (clamp + (squadTime(Config, guards, level, n)))
			+ (def.objects - 1) * def.spread / 2 / OW.SPEED
	elseif g == "shards" then
		local count = EventPlan.crowdCount(EC, def, n)
		local hop = def.spread / math.sqrt(count) / OW.SPEED
		return math.ceil(count / n) * (hop + def.fallTime / 2)
	end
	return def.length
end

-- One contract's seconds from the board for n heroes (the squad fights beside the owner)
function OW.contractTime(Config: any, id: string, level: number, n: number): number
	local CC = Config.Contracts
	local t = CC.types[id]
	local kind = ContractPlan.kind(CC, id)
	local go = OW.SITE / OW.SPEED
	local hop = OW.HOP / OW.SPEED
	local function kill(list: { any }): number
		return (squadTime(Config, evRows(Config, list, level, n, false), level, n))
	end
	local hold = IncidentPlan.holdRate(Config.Incidents, n)
	if kind == "DroneSweep" then
		return go + t.goal * kill({ t.squad }) + (t.goal - 1) * hop
	elseif kind == "RescueRun" then
		return math.ceil(t.goal / n) * (2 * OW.SITE / OW.SPEED + 1)
	elseif kind == "ShardRecovery" then
		return go + (t.goal - 1) * hop + t.goal
	elseif kind == "Escort" then
		return go + t.goal / t.speed
	elseif kind == "VaultJob" then
		return go + t.goal * (kill({ t.guards }) + t.crack / hold) + (t.goal - 1) * hop
	elseif kind == "Stakeout" then
		return go + t.goal * (6 + t.photoTime) + (t.goal - 1) * hop
	elseif kind == "Bounty" then
		local _, kindName = ContractPlan.bounty(CC, 1, level, ContractPlan.readyFor(Config), id)
		local hp = Formulas.enemyHealth(Config, kindName, level + t.elite.levelBonus) * t.elite.hpMult
		return go + hp / (n * OW.dps(Config, level)) + kill({ t.escort })
	elseif kind == "Demolition" then
		local p = IncidentPlan.targetHp(Config, CC, t.hits, level) / (n * OW.dps(Config, level))
		return go + t.goal * p + kill(t.guards)
	elseif kind == "RooftopCourier" then
		return go * 0.6 + (t.goal + 1) * (60 / OW.SPEED) + t.goal
	elseif kind == "Defusal" then
		return go + t.goal * (kill({ t.guards }) + t.defuse / hold) + (t.goal - 1) * hop
	elseif kind == "PhotoRecon" then
		return go + t.goal * 7 + (t.goal - 1) * hop
	elseif kind == "GeneratorHold" then
		return go + t.goal
	end
	return go + 60
end

-- Does a contract of this kind have robots a helper can hit (the helper share before pass 34)?
function OW.contractRobots(Config: any, id: string): boolean
	local k = ContractPlan.kind(Config.Contracts, id)
	return k == "DroneSweep"
		or k == "Escort"
		or k == "VaultJob"
		or k == "Bounty"
		or k == "Demolition"
		or k == "Defusal"
		or k == "GeneratorHold"
end

-- (pass 34) are squadmates near the owner paid the helper share for every contract (ContractService.payHelpers)?
OW.squadShare = true

---------------------------------------------------------------------------
-- The walk
---------------------------------------------------------------------------

local function dist(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

-- opts: level, n (1 or 3), side ("hero"), policy ("incidents", "contracts", "mixed"), seed, area ("downtown"),
-- old (the pre-pass picks: the last spawn only, the board's window offers): true to walk the code as it was.
function OW.run(Config: any, opts: any): any
	local IC, EC, CC = Config.Incidents, Config.Events, Config.Contracts
	local S = IC.spawner
	local level = opts.level
	local n = opts.n or 1
	local side = opts.side or "hero"
	local policy = opts.policy or "incidents"
	local rng = Rng.new(opts.seed or 34)
	local valid = OW.AREAS[opts.area or "downtown"]
	local T = (opts.minutes or OW.MINUTES) * 60
	local t = 0
	local x, z = 0, 0
	local pay: { [string]: { credits: number, renown: number, time: number, count: number } } = {}
	local function earn(kind: string, credits: number, renown: number, dt: number)
		local p = pay[kind]
		if not p then
			p = { credits = 0, renown = 0, time = 0, count = 0 }
			pay[kind] = p
		end
		p.credits += credits
		p.renown += renown
		p.time += dt
		p.count += 1
	end
	-- incidents round the squad: each hero keeps 2
	local owners = {}
	for i = 1, n do
		owners[i] = { next = 0, recent = {} :: { string }, last = nil :: string? }
	end
	local incs: { any } = {}
	local spawnSeed = 0
	-- the templates up round hero i (IncidentService's activeOf): their own and any within the spawner radius
	local function owned(i: number): { string }
		local out = {}
		for _, inc in incs do
			if inc.owner == i or dist(inc.x, inc.z, x, z) <= S.radius then
				table.insert(out, inc.tid)
			end
		end
		return out
	end
	local function mine(i: number): { any }
		local out = {}
		for _, inc in incs do
			if inc.owner == i then
				table.insert(out, inc)
			end
		end
		return out
	end
	local function refill()
		for i, hm in owners do
			while #mine(i) < S.perHero and t >= hm.next do
				local avoid = if opts.old then hm.last else IncidentPlan.avoidFor(IC, hm.recent, owned(i))
				local tid =
					IncidentPlan.pick(IC, rng, side, valid, avoid, false, false, nil, Config, level, nil)
				if not tid then
					hm.next = t + 1
					break
				end
				local a = rng:range(0, math.pi * 2)
				local r = rng:range(S.minDistance, S.radius)
				local ix, iz = x + math.cos(a) * r, z + math.sin(a) * r
				local close = false
				for _, o in incs do
					if dist(o.x, o.z, ix, iz) < 70 then
						close = true
					end
				end
				if close then
					hm.next = t + 1
					break
				end
				spawnSeed += 1
				table.insert(incs, { tid = tid, x = ix, z = iz, owner = i, born = t, seed = spawnSeed })
				hm.last = tid
				IncidentPlan.remember(IC, hm.recent, tid)
				hm.next = t + 1.5
			end
		end
	end
	-- events (a server already running: the next one due somewhere in its gap)
	local ev = EventPlan.new(EC, 0)
	ev.nextAt = rng:range(30, EC.scheduler.every[2])
	local evRng = Rng.new((opts.seed or 34) + 1)
	local eventsSeen: { string } = {}
	local pending: { id: string, ends: number }? = nil
	local function checkEvent()
		local id = EventPlan.due(if opts.old then OW.oldEvents(EC) else EC, ev, t, evRng)
		if id then
			table.insert(eventsSeen, id)
			pending = { id = id, ends = t + EC.events[id].length }
		end
	end
	-- contracts
	local board: { any } = {}
	local active: { any } = {}
	local doneToday = 0
	local finished: { string } = {}
	local contractSeq: { any } = {}
	local helperPaid = 0
	local seq: { any } = {} -- every activity done: { kind, what, wait, t0, t1 }
	local waits: { number } = {}
	local lastEnd = 0
	local medals: { [string]: number } = { gold = 0, silver = 0, bronze = 0 }
	local function begin(travel: number)
		-- travel (and any wait before it) since the last activity ended
		local w = t - lastEnd + travel
		table.insert(waits, w)
		return w
	end
	local function finish(kind: string, what: string, t0: number, w: number)
		table.insert(seq, { kind = kind, what = what, wait = w, t0 = t0, t1 = t })
		t += OW.READ
		lastEnd = t
	end

	local function doEvent(): boolean
		local p = pending
		if not p then
			return false
		end
		pending = nil
		local travel = math.min(rng:range(OW.EVENT_AWAY[1], OW.EVENT_AWAY[2]) / OW.SPEED, OW.FAST)
		local need = OW.eventTime(Config, p.id, level, n)
		if t + travel + need > p.ends then
			return false -- out of reach or not enough time left: skipped
		end
		local w = begin(travel)
		t += travel
		local t0 = t
		t += need
		local c, r = EventPlan.pay(if opts.old then OW.oldPay(Config) else Config, level, 1)
		earn("event", c * n, r * n, (t - t0 + travel) * n)
		x, z = x + rng:range(-600, 600), z + rng:range(-600, 600)
		finish("event", p.id, t0, w)
		-- the incidents round the old spot went (600 studs off): two new ones each
		incs = {}
		return true
	end

	local function doIncident(): boolean
		refill()
		local best, bestD = nil, math.huge
		for _, inc in incs do
			local d = dist(inc.x, inc.z, x, z)
			if d < bestD then
				best, bestD = inc, d
			end
		end
		if not best then
			-- nothing up yet: wait a second
			t += 1
			return false
		end
		local travel = bestD / OW.SPEED
		local w = begin(travel)
		t += travel
		x, z = best.x, best.z
		local t0 = t
		local r = OW.incident(Config, best.tid, level, n, side, best.seed)
		t += r.t
		-- a real hero is slower than the model's clean run: the medal reads the clear at OW.PLAY times it
		local m = IncidentPlan.medal(
			if opts.old then OW.oldMedal(IC) else IC,
			{ tid = best.tid, started = 0, deadline = r.limit } :: any,
			r.t * rng:range(OW.PLAY[1], OW.PLAY[2])
		)
		medals[m] += 1
		local c, rn = Progress.earn(Config, "incident", level)
		local rc, rr = Progress.earn(Config, "rescue", level)
		earn("incident", c * n + rc * r.rescues, rn * n + rr * r.rescues, (t - t0 + travel) * n)
		table.remove(incs, table.find(incs, best) :: number)
		if not opts.old then
			-- the squadmates who helped remember it too (IncidentService.finish)
			for i, hm in owners do
				if i ~= best.owner then
					IncidentPlan.remember(IC, hm.recent, best.tid)
				end
			end
		end
		owners[best.owner].next = math.max(owners[best.owner].next, t + rng:range(S.refill[1], S.refill[2]))
		finish("incident", best.tid, t0, w)
		return true
	end

	local function doContract(): boolean
		if #active == 0 then
			-- to the board, then 3 offers not taken
			local w = begin(OW.BOARD_AWAY / OW.SPEED)
			t += OW.BOARD_AWAY / OW.SPEED
			local window = (opts.clock0 or 1000000) // CC.board.refresh + t // CC.board.refresh
			board = if opts.old
				then ContractPlan.offers(CC, 7, side, window, level, false, nil, Config)
				else ContractPlan.offers(
					CC,
					7,
					side,
					window,
					level,
					false,
					nil,
					Config,
					{ round = doneToday, avoid = finished }
				)
			for _, o in board do
				if #active < CC.board.maxAccepted then
					table.insert(active, o)
				end
			end
			lastEnd = t - w -- the board trip counts as the next contract's wait
		end
		local c = table.remove(active, 1)
		if not c then
			return false
		end
		local need = OW.contractTime(Config, c.type, level, n)
		local w = begin(0)
		local t0 = t
		t += need
		local cr, rn = ContractPlan.pay(Config, c.type, level, doneToday, false)
		doneToday += 1
		local hc, hr = 0, 0
		if n > 1 and (OW.contractRobots(Config, c.type) or (not opts.old and OW.squadShare)) then
			-- the helper share (an incident's pay) to each helper, at most Contracts.helper.perHour an hour
			for _ = 2, n do
				if helperPaid < CC.helper.perHour * T / 3600 then
					local a, b = Progress.earn(Config, "incident", level)
					hc += a
					hr += b
				end
			end
			helperPaid += 1
		end
		if ContractPlan.kind(CC, c.type) == "RescueRun" then
			local a, b = Progress.earn(Config, "rescue", level)
			cr += a * CC.types[c.type].goal
			rn += b * CC.types[c.type].goal
		end
		earn("contract", cr + hc, rn + hr, (t - t0) * n)
		table.insert(contractSeq, { type = c.type, seed = c.seed })
		table.insert(finished, c.type)
		if #finished > 2 then
			table.remove(finished, 1)
		end
		finish("contract", c.type, t0, w)
		return true
	end

	local sinceContract = 0
	while t < T do
		checkEvent()
		if doEvent() then
			continue
		end
		if policy == "contracts" or (policy == "mixed" and sinceContract >= 2) then
			if doContract() then
				sinceContract = 0
				continue
			end
		end
		if doIncident() then
			sinceContract += 1
		end
	end

	-- repeats: the same template (or contract type, or event) as the one before it
	local function repeats(kind: string): (number, number, number)
		local prev, rep, near, total = nil, 0, 0, 0
		local recent: { string } = {}
		for _, s in seq do
			if s.kind == kind then
				total += 1
				if s.what == prev then
					rep += 1
				end
				if table.find(recent, s.what) then
					near += 1
				end
				prev = s.what
				table.insert(recent, s.what)
				if #recent > 3 then
					table.remove(recent, 1)
				end
			end
		end
		return rep, near, total
	end
	local sameSites = 0
	for i = 2, #contractSeq do
		for j = math.max(1, i - 3), i - 1 do
			if contractSeq[j].type == contractSeq[i].type and contractSeq[j].seed == contractSeq[i].seed then
				sameSites += 1
				break
			end
		end
	end
	local evGoalRepeats = 0
	for i = 2, #eventsSeen do
		if EC.events[eventsSeen[i]].goal == EC.events[eventsSeen[i - 1]].goal then
			evGoalRepeats += 1
		end
	end
	local longest = 0
	for _, w in waits do
		longest = math.max(longest, w)
	end
	local ir, inear, itotal = repeats("incident")
	local cr, cnear, ctotal = repeats("contract")
	return {
		seq = seq,
		pay = pay,
		waits = waits,
		longest = longest,
		incRepeats = ir,
		incNear = inear,
		incidents = itotal,
		conRepeats = cr,
		conNear = cnear,
		contracts = ctotal,
		sameSites = sameSites,
		events = eventsSeen,
		evGoalRepeats = evGoalRepeats,
		medals = medals,
	}
end

-- The scheduler as it was before pass 34 (no recent list, no goal rule)
function OW.oldEvents(EC: any): any
	local c = table.clone(EC)
	c.scheduler = table.clone(EC.scheduler)
	c.scheduler.recent = nil
	return c
end

-- Medals as before pass 34 (a share of the limit only)
function OW.oldMedal(IC: any): any
	local c = table.clone(IC)
	c.medal = table.clone(IC.medal)
	c.medal.par = nil
	return c
end

-- Event pay as it was before pass 34 (the row raw)
function OW.oldPay(Config: any): any
	local c = table.clone(Config)
	c.Events = table.clone(Config.Events)
	c.Events.reward = table.clone(Config.Events.reward)
	c.Events.reward.scaled = nil
	return c
end

-- The deep (a dive run): Credits and Renown a minute over the caches (each opened once a cooldown, about 300 studs
-- apart on the Shelf) and the Sunken Line's commuters (4, a 250-stud swim each way, back after DeepLayout's wait)
function OW.deep(Config: any, level: number): any
	local D = Config.Deep
	local shelf = math.max(level, D.zoneFloor.shelf)
	local cc, cr = Progress.earn(Config, "deepCache", shelf)
	local per = 300 / OW.SWIM + 1
	local rc, rr = Progress.earn(Config, "deepRescue", math.max(level, D.zoneFloor.line))
	local trip = 2 * 250 / OW.SWIM + 1
	return {
		cache = { credits = cc / per * 60, renown = cr / per * 60, each = cc, count = D.caches.count },
		commuter = { credits = rc / trip * 60, renown = rr / trip * 60, each = rc },
		-- the whole set's pay and the minutes it takes, then nothing new for the rest of its cooldown
		burst = (D.caches.count * per + 4 * trip) / 60,
		cooldown = D.caches.cooldown / 60,
	}
end

return OW
