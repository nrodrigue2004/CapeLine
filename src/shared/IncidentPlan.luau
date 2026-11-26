--!strict
-- IncidentPlan: the rules of incidents as plain data (spec: Incident spawner; Incidents table). The server's
-- IncidentService places the robots, citizens and props; this decides which template, rolls its steps,
-- tracks progress, the medal and the hold speed, so Lune tests every rule.
-- * pick: a template the hero's side can play at a spot kind that exists near them; villain-side templates
--   are 30% likelier at night; never the same template twice in a row for a hero when there is a choice;
--   Raid prep only while a boss counts down (and then it is preferred). Given Config and the zone level, a
--   template whose `requires` robot types are switched off or not unlocked yet is skipped.
-- * new: an incident with its steps rolled (robot counts) and a deadline. A row's robot type that is off
--   or not unlocked at the level uses the row's fallback (or is dropped). Heroic (Shared.HeroicRules) adds a
--   robot to each squad step and some time.
-- * advance: progress on the current step; returns "step" when a step finishes, "done" after the last.
-- * shell / endBarrage: the barrage step's blocks and misses.

local HeroicRules = if script then require(script.Parent.HeroicRules) else (require :: any)("./HeroicRules")
local EnemyVariety = if script
	then require(script.Parent.EnemyVariety)
	else (require :: any)("./EnemyVariety")
local BossMath = if script then require(script.Parent.BossMath) else (require :: any)("./BossMath")

local IncidentPlan = {}

-- Every step kind the server knows how to build (tests check each template uses only these)
IncidentPlan.KINDS = {
	"defeat",
	"rescue",
	"hold",
	"object",
	"runner",
	"nest",
	"leader",
	"find",
	"convoy",
	"barrage",
	"tug",
	"unmask", -- WP5: the Suspicious Hero's costumed fake (crack its mask)
}

-- A template's step rows for one side (WP5): a row with `side` runs only for that side's incidents, so a
-- both-sides template can end on a side-flavoured goal
function IncidentPlan.rows(t: any, side: string?): { any }
	local out = {}
	for _, row in t.steps do
		if row.side == nil or side == nil or row.side == side then
			table.insert(out, row)
		end
	end
	return out
end

-- WP5: the costumes an unmask row may wear at this level: its `dress` ids (Config.Incidents.dress) whose
-- suit is switched on and unlocked
function IncidentPlan.dresses(Config: any, row: any, level: number): { string }
	local out = {}
	for _, id in row.dress or {} do
		local d = Config.Incidents.dress and Config.Incidents.dress[id]
		if d and IncidentPlan.kindReady(Config, d.suit, level) then
			table.insert(out, id)
		end
	end
	return out
end

export type Step = {
	kind: string,
	need: number, -- robots to beat, citizens to carry, seconds to hold, 1 object, 1 runner, shells to block
	have: number,
	spawn: { { kind: string, n: number } }?, -- squad steps: what to spawn
	leader: string?, -- leader: the robot type that must fall
	missed: number?, -- barrage: shells that landed
	def: any, -- the template's step row
	spawned: number?, -- (polish pass 21) robots put out for the step so far (its squad and reinforcements)
	addAt: number?, -- (polish pass 21) no reinforcements before this
}

export type Incident = {
	tid: string,
	num: number,
	level: number,
	heroic: boolean,
	step: number,
	steps: { Step },
	started: number,
	deadline: number,
	done: boolean,
	failed: boolean,
	clocked: boolean?, -- (polish pass 25) the time limit is running (holdClock)
}

-- The level a robot type unlocks at in open-world fights (Config.Enemies.variety.swaps); 1 for the first
-- robots, which every level has
function IncidentPlan.unlockLevel(Config: any, kind: string): number
	local v = Config.Enemies.variety
	for _, sw in (v and v.swaps) or {} do
		if sw.kind == kind then
			return sw.level
		end
	end
	return 1
end

-- May a fight at this level have this robot type? (switched on, and unlocked)
function IncidentPlan.kindReady(Config: any, kind: string, level: number): boolean
	return EnemyVariety.enabled(Config, kind) and level >= IncidentPlan.unlockLevel(Config, kind)
end

-- Can this template run at this level? Its `requires` types are on and unlocked, and its minLevel is met.
function IncidentPlan.available(cfg: any, Config: any, tid: string, level: number): boolean
	local t = cfg.templates[tid]
	if not t then
		return false
	end
	if t.minLevel and level < t.minLevel then
		return false
	end
	for _, kind in t.requires or {} do
		if not IncidentPlan.kindReady(Config, kind, level) then
			return false
		end
	end
	-- WP5: an unmask step needs a costume whose suit is on
	for _, row in t.steps do
		if row.dress and #IncidentPlan.dresses(Config, row, level) == 0 then
			return false
		end
	end
	return true
end

-- The level a template needs (its requires' unlock levels and minLevel)
function IncidentPlan.levelFor(cfg: any, Config: any, tid: string): number
	local t = cfg.templates[tid]
	local lvl = t.minLevel or 1
	for _, kind in t.requires or {} do
		lvl = math.max(lvl, IncidentPlan.unlockLevel(Config, kind))
	end
	return lvl
end

-- One { kind, min, max, fallback... } row at a level: itself, its fallback, or nil (dropped). Without
-- Config, as written.
function IncidentPlan.resolveRow(Config: any?, row: any, level: number): { any }?
	if not Config or IncidentPlan.kindReady(Config, row[1], level) then
		return row
	end
	-- the fallback: { kind, min, max, fallbackKind, fallbackMin, fallbackMax }
	local fb = row[4]
	if fb and IncidentPlan.kindReady(Config, fb, level) then
		return { fb, row[5] or row[2], row[6] or row[3] }
	end
	return nil
end

-- A robot type for a one-robot slot (the convoy, the leader): itself, the fallback, or nil
function IncidentPlan.resolveKind(Config: any?, kind: string, fallback: string?, level: number): string?
	if not Config or IncidentPlan.kindReady(Config, kind, level) then
		return kind
	end
	if fallback and IncidentPlan.kindReady(Config, fallback, level) then
		return fallback
	end
	return nil
end

-- Templates this hero could get. valid: where-kinds that exist near the hero ({ street = true, ... }).
-- With Config and level, templates whose robots are off or not unlocked yet are left out.
function IncidentPlan.choices(
	cfg: any,
	side: string,
	valid: { [string]: boolean },
	prep: boolean,
	Config: any?,
	level: number?
): { string }
	local out = {}
	for _, tid in cfg.order do
		local t = cfg.templates[tid]
		local sideOk = t.side == "both" or t.side == side
		local whereOk = t.where == "any" or valid[t.where] == true
		local prepOk = (t.prep == true) == false or prep
		local readyOk = not Config or IncidentPlan.available(cfg, Config, tid, level or 1)
		if sideOk and whereOk and prepOk and readyOk then
			table.insert(out, tid)
		end
	end
	return out
end

-- (polish pass 34) a hero's recent spawns, oldest first: `tid` added, kept to spawner.recent (1 without it: the last
-- spawn only, as before). Returns the list.
function IncidentPlan.remember(cfg: any, recent: { string }, tid: string): { string }
	table.insert(recent, tid)
	local keep = math.max(1, (cfg.spawner and cfg.spawner.recent) or 1)
	while #recent > keep do
		table.remove(recent, 1)
	end
	return recent
end

-- (polish pass 34) what a hero's next pick leaves out: their recent templates (IncidentPlan.remember: spawned for them
-- or helped with) and the ones up round them now, the latest last. Without spawner.recent only the last spawn (as
-- before).
function IncidentPlan.avoidFor(cfg: any, recent: { string }, active: { string }?): { string }
	-- the older recent ones first (the first given up when nothing else is left), then the ones up now, the latest last
	local out = {}
	for i = 1, #recent - 1 do
		table.insert(out, recent[i])
	end
	if cfg.spawner and cfg.spawner.recent then
		for _, tid in active or {} do
			local i = table.find(out, tid)
			if i then
				table.remove(out, i)
			end
			table.insert(out, tid)
		end
	end
	local latest = recent[#recent]
	if latest then
		local i = table.find(out, latest)
		if i then
			table.remove(out, i)
		end
		table.insert(out, latest)
	end
	return out
end

-- rng: anything with :range(lo, hi) (Rng). boost: { [template] = weight multiplier } (the weekly plot's)
-- last: the hero's last template, or (polish pass 34) a list of them (IncidentPlan.avoidFor, the latest last): every
-- one is left out while another choice stays, else the oldest are given up one at a time (with one, as before)
function IncidentPlan.pick(
	cfg: any,
	rng: any,
	side: string,
	valid: { [string]: boolean },
	last: (string | { string })?,
	night: boolean,
	prep: boolean,
	nightBoost: number?,
	Config: any?,
	level: number?,
	boost: { [string]: number }? -- Everything Left 487: the weekly plot's templates weigh this much more
): string?
	local list = IncidentPlan.choices(cfg, side, valid, prep, Config, level)
	local avoid: { string } = if type(last) == "table" then last elseif last then { last :: string } else {}
	local latest = avoid[#avoid]
	if prep then
		for _, tid in list do
			if cfg.templates[tid].prep and tid ~= latest then
				return tid
			end
		end
	end
	if #list > 1 and #avoid > 0 then
		local kept = {}
		for _, tid in list do
			if not table.find(avoid, tid) then
				table.insert(kept, tid)
			end
		end
		-- (polish pass 34) too few templates for the whole list (a squad at level 5 in the outskirts): the oldest are
		-- given up first, one at a time, so the latest (and the ones up) stay out longest
		local from = 1
		while #kept == 0 and from < #avoid do
			from += 1
			for _, tid in list do
				if not table.find(avoid, tid, from) then
					table.insert(kept, tid)
				end
			end
		end
		if #kept > 0 then
			list = kept
		else
			local i = table.find(list, latest)
			if i then
				table.remove(list, i)
			end
		end
	end
	if #list == 0 then
		return nil
	end
	local weights, total = {}, 0
	for i, tid in list do
		local t = cfg.templates[tid]
		local w = if t.prep then 0.5 else 1
		if night and t.side == "villain" then
			w *= nightBoost or 1.3
		end
		if boost and boost[tid] then
			w *= boost[tid]
		end
		weights[i] = w
		total += w
	end
	local r = rng:range(0, total)
	for i, tid in list do
		r -= weights[i]
		if r <= 0 then
			return tid
		end
	end
	return list[#list]
end

-- Is this a step whose goal is robots (Config.Incidents.kinds[kind].squad)?
function IncidentPlan.isSquad(cfg: any, kind: string): boolean
	local k = cfg.kinds and cfg.kinds[kind]
	return k ~= nil and k.squad == true
end

-- Can this template roll Heroic? Only when something in it gets tougher: a squad or an object
function IncidentPlan.canHeroic(cfg: any, tid: string): boolean
	for _, row in cfg.templates[tid].steps do
		if IncidentPlan.isSquad(cfg, row.kind) or row.kind == "object" then
			return true
		end
	end
	return false
end

local function rollRows(Config: any?, rng: any, rows: { any }, level: number): { { kind: string, n: number } }
	local out = {}
	for _, e in rows do
		local r = IncidentPlan.resolveRow(Config, e, level)
		if r then
			local n = rng:int(r[2], r[3])
			if n > 0 then
				table.insert(out, { kind = r[1], n = n })
			end
		end
	end
	return out
end

local function total(rows: { { kind: string, n: number } }): number
	local n = 0
	for _, r in rows do
		n += r.n
	end
	return n
end

-- opts: Config (robot switches, unlock levels and Heroic need it), heroic, and side (the incident's side:
-- rows for the other side are left out; nil keeps every row)
function IncidentPlan.new(
	cfg: any,
	rng: any,
	tid: string,
	level: number,
	now: number,
	opts: { config: any?, heroic: boolean?, side: string? }?
): Incident
	local t = cfg.templates[tid]
	assert(t, "unknown incident " .. tid)
	local Config = opts and opts.config
	local heroic = (opts and opts.heroic) == true and Config ~= nil
	local steps: { Step } = {}
	for _, row in IncidentPlan.rows(t, opts and opts.side) do
		local step: Step = { kind = row.kind, need = 1, have = 0, spawn = nil, def = row }
		local k = row.kind
		if k == "defeat" or k == "nest" or k == "find" or k == "tug" then
			local spawn = rollRows(Config, rng, row.enemies, level)
			if heroic then
				spawn = HeroicRules.squad(Config, spawn, true)
			end
			step.spawn = spawn
			step.need = math.max(1, total(spawn))
		elseif k == "leader" then
			step.leader = IncidentPlan.resolveKind(Config, row.leader, row.fallback, level) or "BruteBot"
			local escort = rollRows(Config, rng, row.enemies, level)
			if heroic then
				escort = HeroicRules.squad(Config, escort, true)
			end
			step.spawn = escort
			step.need = 1
		elseif k == "convoy" then
			local kind = IncidentPlan.resolveKind(Config, row.enemy, row.fallback or "SparkDrone", level)
				or "SparkDrone"
			local n = row.n + (if heroic then Config.Heroic.extraUnits else 0)
			step.spawn = { { kind = kind, n = n } }
			step.need = n
		elseif k == "barrage" then
			local spawn = rollRows(Config, rng, row.enemies, level)
			if heroic then
				spawn = HeroicRules.squad(Config, spawn, true)
			end
			step.spawn = spawn
			step.need = row.blocks
			step.missed = 0
		elseif k == "rescue" then
			step.need = row.count
		elseif k == "hold" then
			step.need = row.seconds
		end
		table.insert(steps, step)
	end
	local limit = if heroic then HeroicRules.time(Config, t.time, true) else t.time
	return {
		tid = tid,
		num = t.num,
		level = level,
		heroic = heroic,
		step = 1,
		steps = steps,
		started = now,
		deadline = now + limit,
		done = false,
		failed = false,
	}
end

function IncidentPlan.current(inc: Incident): Step?
	return inc.steps[inc.step]
end

-- Progress on the current step (of `kind`). Returns "step", "done" or nil.
function IncidentPlan.advance(inc: Incident, kind: string, amount: number): string?
	local s = inc.steps[inc.step]
	if inc.done or inc.failed or not s or s.kind ~= kind then
		return nil
	end
	s.have = math.min(s.need, s.have + amount)
	if s.have < s.need - 1e-9 then
		return nil
	end
	inc.step += 1
	if inc.step > #inc.steps then
		inc.done = true
		return "done"
	end
	return "step"
end

-- A barrage shell landed: blocked (a hero stood in its ring) counts toward the goal; a miss counts toward
-- the misses, and one more than the step allows fails the incident. Returns "step", "done", "failed" or nil.
function IncidentPlan.shell(inc: Incident, blocked: boolean): string?
	local s = inc.steps[inc.step]
	if inc.done or inc.failed or not s or s.kind ~= "barrage" then
		return nil
	end
	if blocked then
		return IncidentPlan.advance(inc, "barrage", 1)
	end
	s.missed = (s.missed or 0) + 1
	if (s.missed :: number) > (s.def.misses or 0) then
		inc.failed = true
		return "failed"
	end
	return nil
end

-- Every Bomber is down: the barrage is over (the rest of the goal counts as blocked)
function IncidentPlan.endBarrage(inc: Incident): string?
	local s = inc.steps[inc.step]
	if not s or s.kind ~= "barrage" then
		return nil
	end
	return IncidentPlan.advance(inc, "barrage", s.need - s.have)
end

-- (polish pass 25) Hold an incident's clock until a hero gets there (Config.Incidents.spawner.clock): while not
-- `clocked` its start and deadline move with `now`, so the tracker, the medal and the expiry all see the full limit.
-- `near`: a hero who sees it is within clock.near; `age`: seconds since it spawned. Returns true once it runs.
function IncidentPlan.holdClock(cfg: any, inc: Incident, now: number, near: boolean, age: number): boolean
	if inc.clocked then
		return true
	end
	local c = cfg.spawner and cfg.spawner.clock
	if not c or near or age >= c.wait then
		inc.clocked = true
		return true
	end
	local limit = inc.deadline - inc.started
	inc.started = now
	inc.deadline = now + limit
	return false
end

-- Out of time?
function IncidentPlan.expired(inc: Incident, now: number): boolean
	return not inc.done and now >= inc.deadline
end

-- The share done, over all steps (0 to 1), for the tracker bar. part (polish pass 34): the share done inside a step
-- whose own count does not move until its end (a breakable's health, a lone goal robot's: IncidentPlan.within);
-- never shown as the whole step before it is.
function IncidentPlan.fraction(inc: Incident, part: number?): number
	if inc.done then
		return 1
	end
	local n = #inc.steps
	local s = inc.steps[inc.step]
	local within = if s and s.need > 0 then s.have / s.need else 0
	if part and within < 1 then
		within = math.max(within, math.clamp(part, 0, 0.99))
	end
	return math.clamp(((inc.step - 1) + within) / n, 0, 1)
end

-- (polish pass 34) the share of a step done from its goal's health share (1 full, 0 gone): an unmask step ends at the
-- crack (`crack`, the fakes' Config.Enemies.fakes.crack), the scrap step after it runs from the crack to 0, every other
-- breakable or lone robot from full to 0. The tracker's bar sat still for a whole Captain fight (11 s alone), a
-- relay, a tram or the tow (Config.Incidents.single: x2 to x6 health).
function IncidentPlan.within(step: any, share: number, crack: number?): number
	local c = math.clamp(crack or 0.5, 0.01, 0.99)
	local k = step.kind
	local v
	if k == "unmask" then
		v = (1 - share) / (1 - c)
	elseif k == "defeat" and step.def and step.def.keep then
		v = 1 - share / c
	else
		v = 1 - share
	end
	return math.clamp(v, 0, 1)
end

-- "gold" within half the time limit, "silver" within 80%, else "bronze". (polish pass 34) A template with a `par`
-- (seconds: a typical hero's clear alone, Config.Incidents) reads it instead with medal.par's shares: gold within
-- par x medal.par.gold, silver within par x medal.par.silver (both inside the limit; Heroic's longer limit stretches
-- the par alike). Cleared in 10-25% of its limit, every incident was gold.
function IncidentPlan.medal(cfg: any, inc: Incident, now: number): string
	local limit = inc.deadline - inc.started
	local spent = now - inc.started
	local t = inc.tid and cfg.templates[inc.tid]
	local P = cfg.medal.par
	if P and t and t.par and t.time then
		local par = t.par * limit / t.time
		if spent <= math.min(par * P.gold, limit * cfg.medal.gold) then
			return "gold"
		elseif spent <= math.min(par * P.silver, limit * cfg.medal.silver) then
			return "silver"
		end
		return "bronze"
	end
	local used = spent / math.max(limit, 1e-6)
	if used <= cfg.medal.gold then
		return "gold"
	elseif used <= cfg.medal.silver then
		return "silver"
	end
	return "bronze"
end

-- Seconds of hold progress per second for n heroes in the circle
-- The heroes in a hold ring who count for an incident of `side` (polish pass 2, 2026-11-23): only those who see it
-- (IncidentPlan.sees), as only they are paid for it
function IncidentPlan.holders(side: string?, heroes: { any }): { any }
	local out = {}
	for _, h in heroes do
		if IncidentPlan.sees(side, h.side) then
			table.insert(out, h)
		end
	end
	return out
end

function IncidentPlan.holdRate(cfg: any, n: number): number
	if n <= 0 then
		return 0
	end
	local h = cfg.holdRate
	return math.min(h.max, h.first + h.each * (n - 1))
end

-- An object's HP: `hits` hits of the Power a hero of that level has with no gear (30 + 6 x L)
function IncidentPlan.objectHp(Config: any, hits: number, level: number): number
	return math.floor(hits * (Config.Stats.power.base + Config.Stats.power.perLevel * level) + 0.5)
end

-- (polish pass 22) a breakable target's HP at an incident, event or contract on a level curve: `hits` hits of the
-- Power at targets.atLevel, x targets.mult (`tcfg`: Config.Incidents, Config.Events or Config.Contracts), x the
-- typical hero's damage a second at the level against level 20's (Config.Boss.hp.curve, BossMath.hpScale, the
-- curve pass 20 fitted to tests/balance_sim.luau's builds and gear). With no `targets` row, the old objectHp.
-- Was 30 + 6 x L a hit while the typical hero's damage grows 14 times from level 5 to 40: the airship fell in
-- 9 to 13 s at 25 and faster at 40, the tram and relays in 2 s.
function IncidentPlan.targetHp(Config: any, tcfg: any, hits: number, level: number): number
	local t = tcfg and tcfg.targets
	if not t then
		return IncidentPlan.objectHp(Config, hits, level)
	end
	local p = Config.Stats.power
	local power = p.base + p.perLevel * t.atLevel
	return math.max(1, math.floor(hits * (t.mult or 1) * power * BossMath.hpScale(Config, level) + 0.5))
end

-- (polish pass 22) the step goal robots that stand alone (Config.Incidents.single): a leader, the hidden Mimic, the
-- tow's Grappler, the runner, the convoy's medics, the barrage's Bombers, the costumed fake. Their solo health
-- multiplier (1 when the kind has none) and whether a crowd at the step grows it (crowd.single a hero past the
-- first: one robot went down in a second to a crowd).
function IncidentPlan.singleKind(step: any): boolean
	local k = step.kind
	return k == "leader"
		or k == "find"
		or k == "tug"
		or k == "runner"
		or k == "convoy"
		or k == "barrage"
		or k == "unmask"
		or (k == "defeat" and step.def ~= nil and step.def.keep == true)
end

function IncidentPlan.singleMult(cfg: any, kind: string): number
	local s = cfg.single
	local row = s and s[kind]
	return if row and row.hp then row.hp else 1
end

-- The template whose special handling an incident gets (2026-11-22, Everything Left 17: a villain twin like
-- the Syndicate's Tram grab names its hero original with `like`, so the server's tram code runs for it too)
function IncidentPlan.like(cfg: any, tid: string): string
	local t = cfg.templates[tid]
	return if t and t.like then t.like else tid
end

-- The banner for a side
function IncidentPlan.title(cfg: any, tid: string, side: string): (string, string)
	local t = cfg.templates[tid]
	if side == "villain" then
		return t.villainName or t.name, t.villainText or t.text
	end
	return t.name, t.text
end

-- The tracker's line for step `i` of a template (fixed text: the step's own, else its kind's); `i` counts
-- the side's own rows (IncidentPlan.rows)
function IncidentPlan.stepText(cfg: any, tid: string, i: number, side: string): string
	local t = cfg.templates[tid]
	local row = t and IncidentPlan.rows(t, side)[i]
	if not row then
		return ""
	end
	if side == "villain" and row.villainText then
		return row.villainText
	end
	return row.text or (cfg.kinds and cfg.kinds[row.kind] and cfg.kinds[row.kind].text) or ""
end

-- side-content (nate, 2026-11-19: "Side/radiant quests should be different for hero/villain. You should only see the
-- ones for your side"): an incident belongs to the side of the hero it spawned for; only that side sees it, helps
-- it and is paid for it (a "both" template plays the same goal on each side, in each side's own words)
function IncidentPlan.sees(incSide: string?, heroSide: string?): boolean
	return (incSide or "hero") == (heroSide or "hero")
end

-- The "both" templates' missing villain words (the tests read it): a villainName of its own, a villainText and a
-- villainText on every shared row with a line
function IncidentPlan.sideGaps(cfg: any): { string }
	local bad = {}
	for tid, t in cfg.templates do
		if t.side == "both" then
			if not t.villainName or t.villainName == t.name then
				table.insert(bad, tid .. ": villainName")
			end
			if not t.villainText or t.villainText == t.text then
				table.insert(bad, tid .. ": villainText")
			end
			for i, row in t.steps do
				if row.side == nil and row.text and (not row.villainText or row.villainText == row.text) then
					table.insert(bad, string.format("%s step %d: villainText", tid, i))
				end
			end
		end
	end
	table.sort(bad)
	return bad
end

-- (polish pass 21) a crowd's size for a site: `n` heroes (a smoothed or peak count, may be fractional), between 1
-- and cap, as a multiplier of its one-hero amount: 1 + per x (n - 1). Incidents and events share it (their own
-- `crowd` rows); solo (1 or fewer) is always x1.
function IncidentPlan.crowdMult(crowd: any, n: number, per: number): number
	return 1 + per * (math.clamp(n, 1, crowd.cap) - 1)
end

-- (polish pass 21) the robots a defeat or nest step should have put out for `n` heroes at it (Config.Incidents.crowd):
-- its rolled squad x crowdMult(robots), rounded. A crowd broke a 4 to 8 robot squad in two seconds and a latecomer
-- found nothing to hit (and no pay).
function IncidentPlan.crowdNeed(cfg: any, base: number, n: number): number
	local c = cfg.crowd
	return math.min(
		base + (c.maxAdd or math.huge),
		math.floor(base * IncidentPlan.crowdMult(c, n, c.robots) + 0.5)
	)
end

-- (polish pass 21) how many reinforcements to send now for a step with `n` heroes at it: the gap up to crowdNeed,
-- only for defeat and nest steps, only while under crowd.upTo of the step is done (the finish never grows), at most
-- every crowd.gap s. Robots already out are never taken back (a leaver leaves them for whoever stays).
function IncidentPlan.reinforce(cfg: any, step: Step, n: number, now: number): number
	local c = cfg.crowd
	if not c or (step.kind ~= "defeat" and step.kind ~= "nest") or not step.spawned then
		return 0
	end
	if now < (step.addAt or 0) or step.have >= step.need * c.upTo then
		return 0
	end
	local base = 0
	for _, r in step.spawn or {} do
		base += r.n
	end
	local want = IncidentPlan.crowdNeed(cfg, base, n)
	return math.max(0, want - (step.spawned :: number))
end

-- (polish pass 21) `k` reinforcements as spawn rows, shared over a squad's rows by their sizes (largest first)
function IncidentPlan.crowdRows(
	spawn: { { kind: string, n: number } },
	k: number
): { { kind: string, n: number } }
	local out = {}
	if k <= 0 or #spawn == 0 then
		return out
	end
	local total = 0
	for _, r in spawn do
		total += r.n
	end
	local left = k
	for i, r in spawn do
		local n = if i == #spawn then left else math.min(left, math.floor(k * r.n / math.max(total, 1) + 0.5))
		if n > 0 then
			table.insert(out, { kind = r.kind, n = n })
			left -= n
		end
	end
	return out
end

-- (polish pass 21) an object's health for `n` heroes at it, keeping its share (a leaver never refills it):
-- returns the new hp and max for a one-hero max `base`
function IncidentPlan.crowdHp(
	crowd: any,
	hp: number,
	maxHp: number,
	base: number,
	n: number,
	per: number? -- (polish pass 22) the share a hero adds (default crowd.objects; crowd.single for a lone robot)
): (number, number)
	local want = math.floor(base * IncidentPlan.crowdMult(crowd, n, per or crowd.objects) + 0.5)
	if want == maxHp or maxHp <= 0 or hp <= 0 then
		return hp, maxHp
	end
	return math.max(1, hp / maxHp * want), want
end

-- (polish pass 22) a rescue step's citizens for `n` heroes at it (the most seen at once): its count, plus
-- crowd.citizens.each a hero past the first, at most crowd.citizens.maxAdd more; a one-person rescue (the cat, the
-- driver) stays one. Was fixed: a crowd of six carried Tower fire's 3 citizens in one trip and half got nothing.
function IncidentPlan.crowdCitizens(cfg: any, count: number, n: number): number
	local c = cfg.crowd
	local k = c and c.citizens
	if not k or count < 2 then
		return count
	end
	local add = math.floor(k.each * (math.clamp(n, 1, c.cap) - 1) + 0.5)
	return count + math.min(k.maxAdd, add)
end

-- (polish pass 21) the crowd a site follows, smoothed: up at once to the heroes there now, down crowd.fall a
-- second (a hero Downed or chasing a runner for a moment does not shrink it)
function IncidentPlan.crowdStep(crowd: any, cur: number, here: number, dt: number): number
	if here >= cur then
		return here
	end
	return math.max(here, cur - crowd.fall * dt)
end

-- (polish pass 16) has a device's incident gone stale? The server sends each known incident's row at least every
-- Config.Net.stateKeep s and a GONE row when it forgets it; a row missed (the GONE lost in a slot switch, a teleport
-- or a burst) left its marker and tracker up for good. Four keep periods with no row: the device drops it.
function IncidentPlan.stale(Config: any, seenAt: number, now: number): boolean
	return now - seenAt > (Config.Net.stateKeep or 5) * 4
end

return IncidentPlan
