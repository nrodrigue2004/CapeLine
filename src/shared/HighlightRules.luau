--!strict
-- HighlightRules (Lane C mobile8): which Highlight outlines a device draws. Every Highlight costs the GPU a pass of
-- its own and Roblox draws at most 31 at once (past that some just do not show, with no say in which), so with 30
-- heroes charging, in forms and outlined by robots' hit flashes a phone spent its frame on outlines and the one that
-- mattered (your own hero's) could be the one dropped. Each candidate has a priority (your own hero first, then a
-- HlPriority attribute) and a distance from the camera; the highest priority, then the nearest, up to the preset's
-- cap are drawn. Pure, so Lune tests it.

local HighlightRules = {}

export type Candidate = { id: any, pri: number, dist: number }

-- the ids drawn: the first `cap` by priority (higher first), then distance (nearer first), then id order kept
function HighlightRules.pick(list: { Candidate }, cap: number): { [any]: boolean }
	local order = table.clone(list)
	local index: { [any]: number } = {}
	for i, c in list do
		index[c.id] = i
	end
	table.sort(order, function(a, b)
		if a.pri ~= b.pri then
			return a.pri > b.pri
		end
		if a.dist ~= b.dist then
			return a.dist < b.dist
		end
		return index[a.id] < index[b.id]
	end)
	local on: { [any]: boolean } = {}
	for i = 1, math.min(math.max(0, math.floor(cap)), #order) do
		on[order[i].id] = true
	end
	return on
end

return HighlightRules
