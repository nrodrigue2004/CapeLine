--!strict
-- PlotRules: Update 2's weekly villain plot as pure rules (Everything Left 487; Config.Plots, PlotService). Lune
-- tests it.
-- * week(t): Monday weeks since 1970, the same weeks as the episodes (PassRules.week) and the world seed.
-- * pick(Config, week): the week's plot, seeded: each run of #plots weeks plays every plot once in a seeded order,
--   and a run never starts with the plot the last one ended on (no plot twice in a row). Every server agrees.
-- * points(Config, plot, key): what an action is worth to the plot's bar, from the counting keys PassService
--   already uses (incident, incident:<template>, contract, kill:<robot>, boss) plus event and event:<id> (an
--   event that paid you). A plot incident counts both its keys (10 + 30).
-- * incidentBoost / eventWeights: how the plot tilts the spawns (IncidentPlan.pick's boost, EventPlan.due's
--   weights, multiplied with the episode's).
-- * stage(Config, pts): stages reached and the share of the way to the next.
-- * The save (profile.plot): week, v and s (your points on each side this week), got (effort paid: bit 1 the
--   Vigil's, bit 2 the Syndicate's), vSeen / sSeen (the highest stage each side reached while you played this
--   week) and vPaid / sPaid (stages paid). claim() pays what is owed; roll() pays last week's leftovers and
--   starts the new week.

local Rng = if script then require(script.Parent.Rng) else (require :: any)("./Rng")

local PlotRules = {}

function PlotRules.week(t: number): number
	return (math.floor(t / 86400) + 3) // 7
end

function PlotRules.weekEnds(t: number): number
	return ((PlotRules.week(t) + 1) * 7 - 3) * 86400
end

-- The seeded order of one run of weeks (before the no-repeat fix)
local function rawOrder(Config: any, run: number): { number }
	local n = #Config.Plots.plots
	local order = {}
	for i = 1, n do
		order[i] = i
	end
	local rng = Rng.new(Rng.hash(Config.Plots.salt, run))
	for i = n, 2, -1 do
		local j = rng:int(1, i)
		order[i], order[j] = order[j], order[i]
	end
	return order
end

function PlotRules.order(Config: any, run: number): { number }
	local order = rawOrder(Config, run)
	local n = #order
	if n >= 3 then
		local before = rawOrder(Config, run - 1)
		if order[1] == before[n] then
			order[1], order[2] = order[2], order[1]
		end
	end
	return order
end

-- The week's plot row and its index in Config.Plots.plots (nil when plots are off)
function PlotRules.pick(Config: any, week: number): (any?, number)
	local P = Config.Plots
	local n = #P.plots
	if not P.on or n == 0 then
		return nil, 0
	end
	local run, at = week // n, week % n + 1
	local i = PlotRules.order(Config, run)[at]
	return P.plots[i], i
end

function PlotRules.now(Config: any, t: number): (any?, number, number)
	local w = PlotRules.week(t)
	local plot, i = PlotRules.pick(Config, w)
	return plot, i, w
end

function PlotRules.byNum(Config: any, num: number): any?
	for _, p in Config.Plots.plots do
		if p.num == num then
			return p
		end
	end
	return nil
end

-- "v" for the Vigil (heroes), "s" for the Syndicate (villains)
function PlotRules.sideKey(side: string?): string
	return if side == "villain" then "s" else "v"
end

-- What one count of `key` is worth to the plot's bar
function PlotRules.points(Config: any, plot: any, key: string): number
	local pts = Config.Plots.points
	local base, rest = string.match(key, "^([^:]+):(.+)$")
	if not base then
		return pts[key] or 0
	end
	if base == "incident" then
		return if table.find(plot.incidents, rest) then pts.plotIncident else 0
	elseif base == "event" then
		return if table.find(plot.events, rest) then pts.plotEvent else 0
	elseif base == "kill" then
		return if table.find(plot.robots, rest) then pts.plotRobot else 0
	end
	return 0
end

-- The plot's incident templates' spawn weights ({ [template] = mult }, for IncidentPlan.pick)
function PlotRules.incidentBoost(Config: any, plot: any?): { [string]: number }
	local out = {}
	for _, tid in if plot then plot.incidents else {} do
		out[tid] = Config.Plots.incidentBoost
	end
	return out
end

-- The random events' weights with the plot's events boosted (base: the episode's; missing ids weigh 1)
function PlotRules.eventWeights(Config: any, plot: any?, base: { [string]: number }?): { [string]: number }
	local out = table.clone(base or {})
	for _, id in if plot then plot.events else {} do
		out[id] = (out[id] or 1) * Config.Plots.eventBoost
	end
	return out
end

-- Stages reached with `pts` and the share of the way to the next (1 once every stage is reached)
function PlotRules.stage(Config: any, pts: number): (number, number)
	local S = Config.Plots.stages
	local reached, from = 0, 0
	for i, need in S do
		if pts >= need then
			reached, from = i, need
		else
			return reached, math.clamp((pts - from) / (need - from), 0, 1)
		end
	end
	return reached, 1
end

-- The big screens' bar line: plot num, stages reached by each side, in one number (and back)
function PlotRules.packNews(num: number, vStage: number, sStage: number): number
	return num * 100 + math.clamp(vStage, 0, 9) * 10 + math.clamp(sStage, 0, 9)
end

function PlotRules.unpackNews(a: number): (number, number, number)
	return a // 100, (a // 10) % 10, a % 10
end

---------------------------------------------------------------------------
-- The save
---------------------------------------------------------------------------

export type Save = {
	week: number,
	v: number,
	s: number,
	got: number,
	vSeen: number,
	sSeen: number,
	vPaid: number,
	sPaid: number,
}

function PlotRules.fresh(week: number): Save
	return { week = week, v = 0, s = 0, got = 0, vSeen = 0, sSeen = 0, vPaid = 0, sPaid = 0 }
end

function PlotRules.add(pp: Save, side: string, pts: number)
	if side == "s" then
		pp.s += pts
	else
		pp.v += pts
	end
end

-- The stages each side has reached as this player sees them (kept at the highest)
function PlotRules.see(pp: Save, vStage: number, sStage: number)
	pp.vSeen = math.max(pp.vSeen, vStage)
	pp.sSeen = math.max(pp.sSeen, sStage)
end

-- What is owed now, without paying it: { credits, renown, xp, effort = n, stages = n }
function PlotRules.owed(Config: any, pp: Save): { [string]: number }
	local P = Config.Plots
	local out = { credits = 0, renown = 0, xp = 0, effort = 0, stages = 0 }
	local function side(pts: number, bit: number, seen: number, paid: number)
		if pts < P.effortPts then
			return
		end
		if not bit32.btest(pp.got, bit) then
			out.effort += 1
		end
		out.stages += math.max(0, seen - paid)
	end
	side(pp.v, 1, pp.vSeen, pp.vPaid)
	side(pp.s, 2, pp.sSeen, pp.sPaid)
	local E, St = P.rewards.effort, P.rewards.stage
	for _, k in { "credits", "renown", "xp" } do
		out[k] = out.effort * E[k] + out.stages * St[k]
	end
	return out
end

-- Pay what is owed: marks it paid and returns the totals (owed's table)
function PlotRules.claim(Config: any, pp: Save): { [string]: number }
	local out = PlotRules.owed(Config, pp)
	local need = Config.Plots.effortPts
	if pp.v >= need then
		pp.got = bit32.bor(pp.got, 1)
		pp.vPaid = math.max(pp.vPaid, pp.vSeen)
	end
	if pp.s >= need then
		pp.got = bit32.bor(pp.got, 2)
		pp.sPaid = math.max(pp.sPaid, pp.sSeen)
	end
	return out
end

-- A new week: last week's unpaid rewards (nil if none, or the save is already on this week), then reset
function PlotRules.roll(Config: any, pp: Save, week: number): { [string]: number }?
	if pp.week == week then
		return nil
	end
	local owed: { [string]: number }? = nil
	if pp.week ~= 0 then
		local o = PlotRules.claim(Config, pp)
		if o.credits > 0 or o.renown > 0 or o.xp > 0 then
			owed = o
		end
	end
	local f = PlotRules.fresh(week)
	for k, v in f do
		(pp :: any)[k] = v
	end
	return owed
end

return PlotRules
