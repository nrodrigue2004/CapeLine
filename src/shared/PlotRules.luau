--!strict
-- PlotRules: the weekly villain plot as pure rules (Config.Plots; Everything Left 487). The week's plot, the
-- points an action is worth to a side, the meter, the marks it crosses and who is paid when a round ends.
-- No Roblox instances: Server.PlotService runs it, tests/plot_test.luau checks it.

local PlotRules = {}

export type Round = {
	meter: number, -- -goal (foiled) to +goal (pulled off)
	by: { [any]: string }, -- who added points this round -> their side
	marks: { [string]: boolean }, -- the marks already toasted ("villain:0.5", "hero:0.25")
}

-- The week's plot (week: Shared.PassRules.week)
function PlotRules.plot(P: any, week: number): any
	return P.plots[week % #P.plots + 1]
end

function PlotRules.newRound(): Round
	return { meter = 0, by = {}, marks = {} }
end

-- Points `key` (a PassService.count key, maybe "incident:<template>") is worth to `side` this week
function PlotRules.points(P: any, plot: any, side: string, key: string, n: number?): number
	local base, arg = string.match(key, "^(%a+):?(.*)$")
	if not base then
		return 0
	end
	if base == "incident" and arg ~= "" then
		-- the template's own key: counted only when it is the plot's (the bare "incident" is counted as well)
		local mine = if side == "villain" then plot.villain else plot.hero
		return if table.find(mine, arg) then P.points.incident * (P.focus - 1) * (n or 1) else 0
	end
	if arg ~= "" then
		return 0 -- kill:<kind> and the like count only bare
	end
	return (P.points[base] or 0) * (n or 1)
end

-- Add a side's points; returns the new meter, the end reached ("villain" pulled off, "hero" foiled, or nil) and
-- the marks newly crossed (shares of the goal, for the toasts)
function PlotRules.add(
	P: any,
	round: Round,
	who: any,
	side: string,
	pts: number
): (number, string?, { number })
	local crossed = {}
	if pts <= 0 or (side ~= "hero" and side ~= "villain") then
		return round.meter, nil, crossed
	end
	round.by[who] = side
	local sign = if side == "villain" then 1 else -1
	round.meter = math.clamp(round.meter + sign * pts, -P.goal, P.goal)
	for _, m in P.marks do
		local key = side .. ":" .. m
		if not round.marks[key] and round.meter * sign >= m * P.goal then
			round.marks[key] = true
			table.insert(crossed, m)
		end
	end
	local done = if round.meter >= P.goal then "villain" elseif round.meter <= -P.goal then "hero" else nil
	return round.meter, done, crossed
end

-- Who is paid when `winner` ends the round: everyone on that side who added points this round
function PlotRules.paid(round: Round, winner: string): { any }
	local out = {}
	for who, side in round.by do
		if side == winner then
			table.insert(out, who)
		end
	end
	return out
end

-- The meter as a share for a side's view: 0 to 1 toward that side's end
function PlotRules.share(P: any, meter: number, side: string): number
	local sign = if side == "villain" then 1 else -1
	return math.clamp(meter * sign / P.goal, -1, 1)
end

return PlotRules
