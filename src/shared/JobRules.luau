--!strict
-- JobRules: the Scout and HQ Operator jobs as plain rules (Everything Left 492; Config.Jobs). Pure, so Lune checks it.
-- A hero's jobs table (ProfileSchema character `jobs`): pick (the job's name, "" for none), xp (job -> progress), ops
-- (the Operator's slots: { o = the op's list index, e = its end time } or false), seed (the hero's own ops draw).

local JobRules = {}

export type Jobs = { pick: string, xp: { [string]: number }, ops: { any }, seed: number }

function JobRules.default(Config: any): Jobs
	local xp = {}
	for _, id in Config.Jobs.order do
		xp[id] = 0
	end
	return { pick = "", xp = xp, ops = { false, false, false }, seed = 0 }
end

-- The rank (1 to #ranks) a job's progress is at
function JobRules.rank(Config: any, xp: number): number
	local r = 1
	for i, need in Config.Jobs.ranks do
		if xp >= need then
			r = i
		end
	end
	return r
end

-- Progress into the current rank and the next rank's need (nil at the top)
function JobRules.toNext(Config: any, xp: number): (number, number?)
	local r = JobRules.rank(Config, xp)
	local need = Config.Jobs.ranks[r + 1]
	return xp, need
end

-- A job's perk value at a rank: the highest rank's value of `key` at or under it (nil when none yet)
function JobRules.perk(Config: any, job: string, rank: number, key: string): any
	local def = Config.Jobs.jobs[job]
	local best, at = nil, 0
	if def then
		for r, p in def.perks do
			if r <= rank and r > at and p[key] ~= nil then
				best, at = p[key], r
			end
		end
	end
	return best
end

-- This hero's perk value for its picked job (nil when the job isn't picked)
function JobRules.mine(Config: any, jobs: Jobs?, job: string, key: string): any
	if not jobs or jobs.pick ~= job then
		return nil
	end
	return JobRules.perk(Config, job, JobRules.rank(Config, jobs.xp[job] or 0), key)
end

function JobRules.valid(Config: any, job: string): boolean
	return Config.Jobs.jobs[job] ~= nil
end

-- Pick a job (or "" for none): true when it changed
function JobRules.pick(Config: any, jobs: Jobs, job: string): boolean
	if job ~= "" and not JobRules.valid(Config, job) then
		return false
	end
	if jobs.pick == job then
		return false
	end
	jobs.pick = job
	return true
end

-- Earn for an action (Config.Jobs.jobs[job].earn[kind]) x count, only on the picked job: the amount and the rank before
-- and after (nil amount when it pays nothing)
function JobRules.earn(
	Config: any,
	jobs: Jobs,
	job: string,
	kind: string,
	count: number?
): (number?, number, number)
	local def = Config.Jobs.jobs[job]
	local per = def and def.earn[kind]
	local before = JobRules.rank(Config, jobs.xp[job] or 0)
	if not Config.Jobs.on or jobs.pick ~= job or not per then
		return nil, before, before
	end
	local amount = math.floor(per * (count or 1) + 0.5)
	if amount <= 0 then
		return nil, before, before
	end
	local cap = Config.Jobs.ranks[#Config.Jobs.ranks] * 2 -- progress keeps counting past max for nothing, capped
	jobs.xp[job] = math.min(cap, (jobs.xp[job] or 0) + amount)
	return amount, before, JobRules.rank(Config, jobs.xp[job])
end

-- The titles a hero's jobs have earned: { id, name } (ranks 5 and 10, kept with the job's progress)
function JobRules.titles(Config: any, jobs: Jobs?): { { id: number, name: string } }
	local out = {}
	if not jobs then
		return out
	end
	for i, id in Config.Jobs.order do
		local def = Config.Jobs.jobs[id]
		local r = JobRules.rank(Config, jobs.xp[id] or 0)
		for rank, p in def.perks do
			if p.title and r >= rank then
				table.insert(
					out,
					{ id = Config.Jobs.titleBase + i * 10 + p.title, name = def.titles[p.title] }
				)
			end
		end
	end
	table.sort(out, function(a, b)
		return a.id < b.id
	end)
	return out
end

-- The ops window a time is in (offers change each window)
function JobRules.window(Config: any, now: number): number
	return now // Config.Jobs.ops.refresh
end

-- The ops on the desk for this hero now: list indexes, no repeats (its own seed and the window)
function JobRules.offers(Config: any, jobs: Jobs, now: number): { number }
	local O = Config.Jobs.ops
	local rank = JobRules.rank(Config, jobs.xp.Operator or 0)
	local n = math.min(#O.list, JobRules.perk(Config, "Operator", rank, "offers") or O.offers)
	local w = JobRules.window(Config, now)
	-- a small LCG from the seed and window: the same desk all window long, a new one after
	local s = (jobs.seed * 7919 + w * 104729) % 2147483647
	local pool = {}
	for i = 1, #O.list do
		pool[i] = i
	end
	local out = {}
	for _ = 1, n do
		s = (s * 48271) % 2147483647
		local k = s % #pool + 1
		table.insert(out, pool[k])
		table.remove(pool, k)
	end
	table.sort(out, function(a, b)
		return O.list[a].minutes < O.list[b].minutes
	end)
	return out
end

-- How many ops slots this hero's Operator rank opens
function JobRules.slots(Config: any, jobs: Jobs): number
	local rank = JobRules.rank(Config, jobs.xp.Operator or 0)
	return math.min(3, JobRules.perk(Config, "Operator", rank, "slots") or Config.Jobs.ops.slots)
end

-- An op's run time in seconds for this hero (rank 6 runs faster)
function JobRules.opSeconds(Config: any, jobs: Jobs, op: number): number
	local def = Config.Jobs.ops.list[op]
	local rank = JobRules.rank(Config, jobs.xp.Operator or 0)
	local f = JobRules.perk(Config, "Operator", rank, "faster") or 1
	return math.floor(def.minutes * 60 * f + 0.5)
end

-- Send an op from the desk into a free slot: the slot, or nil and why ("job", "offer", "busy", "running")
function JobRules.dispatch(Config: any, jobs: Jobs, op: number, now: number): (number?, string?)
	if jobs.pick ~= "Operator" then
		return nil, "job"
	end
	if not table.find(JobRules.offers(Config, jobs, now), op) then
		return nil, "offer"
	end
	local slots = JobRules.slots(Config, jobs)
	for i = 1, slots do
		local s = jobs.ops[i]
		if s and s.o == op and s.w == JobRules.window(Config, now) then
			return nil, "running" -- one run of an op per desk
		end
	end
	for i = 1, slots do
		if not jobs.ops[i] then
			jobs.ops[i] =
				{ o = op, e = now + JobRules.opSeconds(Config, jobs, op), w = JobRules.window(Config, now) }
			return i
		end
	end
	return nil, "busy"
end

-- Collect every finished op: the pay (credits, dust, minutes of job progress) and how many finished. Ops finish even if
-- the hero switched job since (the pay is the op's; only job progress needs the Operator job picked)
function JobRules.collect(Config: any, jobs: Jobs, now: number): (number, number, number, number)
	local credits, dust, minutes, n = 0, 0, 0, 0
	for i = 1, 3 do
		local s = jobs.ops[i]
		if s and now >= s.e then
			local def = Config.Jobs.ops.list[s.o]
			if def then
				credits += def.credits
				dust += def.dust
				minutes += def.minutes
				n += 1
			end
			jobs.ops[i] = false
		end
	end
	return credits, dust, minutes, n
end

-- Repair a saved jobs table in place (unknown picks, bad numbers, bad slots)
function JobRules.repair(Config: any, jobs: any): Jobs
	if type(jobs) ~= "table" then
		return JobRules.default(Config)
	end
	if type(jobs.pick) ~= "string" or (jobs.pick ~= "" and not JobRules.valid(Config, jobs.pick)) then
		jobs.pick = ""
	end
	if type(jobs.xp) ~= "table" then
		jobs.xp = {}
	end
	local cap = Config.Jobs.ranks[#Config.Jobs.ranks] * 2
	for _, id in Config.Jobs.order do
		local v = jobs.xp[id]
		jobs.xp[id] = if type(v) == "number" and v == v then math.clamp(math.floor(v), 0, cap) else 0
	end
	for k in jobs.xp do
		if not JobRules.valid(Config, k) then
			jobs.xp[k] = nil
		end
	end
	local ops = if type(jobs.ops) == "table" then jobs.ops else {}
	local clean: { any } = {}
	for i = 1, 3 do
		local s = ops[i]
		if
			type(s) == "table"
			and type(s.o) == "number"
			and Config.Jobs.ops.list[s.o]
			and type(s.e) == "number"
			and type(s.w) == "number"
		then
			clean[i] = { o = s.o, e = s.e, w = s.w }
		else
			clean[i] = false
		end
	end
	jobs.ops = clean
	jobs.seed = if type(jobs.seed) == "number" and jobs.seed == jobs.seed
		then math.floor(jobs.seed) % 1000003
		else 0
	return jobs
end

-- What the client is sent
function JobRules.view(Config: any, jobs: Jobs, now: number): { [string]: any }
	local ops = {}
	for i = 1, 3 do
		local s = jobs.ops[i]
		ops[i] = if s then { o = s.o, e = s.e } else false
	end
	return {
		pick = jobs.pick,
		xp = table.clone(jobs.xp),
		ops = ops,
		slots = JobRules.slots(Config, jobs),
		offers = JobRules.offers(Config, jobs, now),
		next = (JobRules.window(Config, now) + 1) * Config.Jobs.ops.refresh,
		now = now,
	}
end

return JobRules
