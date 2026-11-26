--!strict
-- ControlRules: map control as plain rules (Everything Left 490; Config.Control). Pure, so Lune checks it.
-- A point's progress runs from -1 (the Syndicate's) to 1 (the Vigil's); its owner flips at the ends and goes back to
-- nobody when the progress crosses 0. One side alone inside moves it toward that side, faster with more of them;
-- both sides inside hold it still; nobody inside lets it settle back to its owner.

local ControlRules = {}

export type Point = {
	id: number,
	region: number,
	name: string,
	x: number,
	z: number,
	owner: string?, -- "vigil", "syndicate" or nil
	progress: number,
}

local WEEK = 7 * 86400
local MONDAY = 4 * 86400 -- os.time 0 was a Thursday

-- Every point in region order, ids 1..n
function ControlRules.points(Config: any): { Point }
	local out = {}
	for r, region in Config.Control.regions do
		for _, p in region.points do
			table.insert(
				out,
				{ id = #out + 1, region = r, name = p.name, x = p.x, z = p.z, owner = nil, progress = 0 }
			)
		end
	end
	return out
end

-- The week a time is in (Monday 00:00 UTC to Monday)
function ControlRules.week(now: number): number
	return (now - MONDAY) // WEEK
end

-- When the next week starts
function ControlRules.nextWeek(now: number): number
	return (ControlRules.week(now) + 1) * WEEK + MONDAY
end

-- Which side a hero counts for (heroes are the Vigil, villains the Syndicate)
function ControlRules.sideOf(heroSide: string?): string
	return if heroSide == "villain" then "syndicate" else "vigil"
end

-- Is (x, z) inside a point's ring?
function ControlRules.inside(Config: any, p: Point, x: number, z: number): boolean
	local dx, dz = x - p.x, z - p.z
	return dx * dx + dz * dz <= Config.Control.radius * Config.Control.radius
end

-- One step: vigil and syndicate are the counted heroes inside. Returns "taken" with the side when the owner flips
-- to a side, "lost" when it goes back to nobody, else nil; and whether it is contested
function ControlRules.step(
	Config: any,
	p: Point,
	vigil: number,
	syndicate: number,
	dt: number
): (string?, string?, boolean)
	local C = Config.Control
	local before = p.progress
	if vigil > 0 and syndicate > 0 then
		return nil, nil, true
	end
	local n = math.max(vigil, syndicate)
	if n > 0 then
		local dir = if vigil > 0 then 1 else -1
		local speed = math.min(C.crowdMax, 1 + C.crowd * (n - 1)) / C.capture
		p.progress = math.clamp(p.progress + dir * speed * dt, -1, 1)
	else
		-- settle back toward the owner's end (or the middle) at half speed
		local home = if p.owner == "vigil" then 1 elseif p.owner == "syndicate" then -1 else 0
		local d = home - p.progress
		local s = 0.5 / C.capture * dt
		p.progress = if math.abs(d) <= s then home else p.progress + (if d > 0 then s else -s)
	end
	if p.progress >= 1 and p.owner ~= "vigil" then
		p.owner = "vigil"
		return "taken", "vigil", false
	elseif p.progress <= -1 and p.owner ~= "syndicate" then
		p.owner = "syndicate"
		return "taken", "syndicate", false
	elseif
		(p.owner == "vigil" and before > 0 and p.progress <= 0)
		or (p.owner == "syndicate" and before < 0 and p.progress >= 0)
	then
		p.owner = nil
		return "lost", nil, false
	end
	return nil, nil, false
end

-- The side holding a region this week from its tally ({ v, s } takes), nil on a tie or none
function ControlRules.holder(t: { v: number, s: number }?): string?
	if not t or (t.v or 0) == (t.s or 0) then
		return nil
	end
	return if (t.v or 0) > (t.s or 0) then "vigil" else "syndicate"
end

-- Add one take to a week's tally ({ [region id] = { v, s } }) in place
function ControlRules.addTake(tally: { [string]: any }, region: string, side: string)
	local t = tally[region] or { v = 0, s = 0 }
	if side == "vigil" then
		t.v += 1
	else
		t.s += 1
	end
	tally[region] = t
end

-- Merge another tally into `into` (a server's unsent takes into the shared total)
function ControlRules.merge(into: { [string]: any }, add: { [string]: any })
	for region, t in add do
		local m = into[region] or { v = 0, s = 0 }
		m.v = (m.v or 0) + (t.v or 0)
		m.s = (m.s or 0) + (t.s or 0)
		into[region] = m
	end
end

-- May this hero be paid for a take now? `ledger` the times it was paid (pruned to the last hour in place)
function ControlRules.payable(Config: any, ledger: { number }, now: number): boolean
	for i = #ledger, 1, -1 do
		if now - ledger[i] >= 3600 then
			table.remove(ledger, i)
		end
	end
	return #ledger < Config.Control.pay.perHour
end

-- (polish pass 21) is a hero's stay in a point's ring paid at its take? At least pay.minIn s inside it on this take
-- (a hero passing through at the last second rode the crowd's 15 s take) and inside within pay.recent s (a hero
-- Downed or knocked out of the ring in the last moments was left out of a take they spent the half minute on).
-- stay: { t = seconds inside since the point was last taken, last = os.clock of the last tick inside }
function ControlRules.credited(Config: any, stay: { t: number, last: number }, now: number): boolean
	local P = Config.Control.pay
	return stay.t >= (P.minIn or 0) and now - stay.last <= (P.recent or 0)
end

-- (polish pass 5, network) has a point's progress moved by what the devices show (ControlService's whole percent)?
function ControlRules.shownMoved(before: number, after: number): boolean
	return math.floor(before * 100 + 0.5) ~= math.floor(after * 100 + 0.5)
end

return ControlRules
