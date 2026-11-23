--!strict
-- SendGate (polish pass 6, network): a state packet goes out when what it says has changed, or once a keep-alive has
-- passed, never again and again with the same numbers. A device that counts a timer down itself (incidents, events)
-- is left to count; the keys leave the timer out. Pure (no Roblox types), so Lune tests it; the services keep one gate
-- a remote (EventState, IncidentUpdate, BossContribution, ContractUpdate) and forget a player when they leave.

local SendGate = {}

export type Gate = {
	keep: number, -- seconds: a packet with the same key still goes out this often
	last: { [any]: { key: string, at: number } },
}

function SendGate.new(keepAlive: number): Gate
	return { keep = keepAlive, last = {} }
end

-- A row's key: its numbers joined, all but the `skip` index (a timer the device counts itself). Booleans and nil
-- count too (so a field that comes and goes changes the key).
local parts: { string } = {}
function SendGate.rowKey(row: { any }, skip: number?): string
	table.clear(parts)
	for i = 1, #row do
		if i ~= skip then
			local v = row[i]
			parts[#parts + 1] = tostring(v)
		end
	end
	return table.concat(parts, ",")
end

-- Several rows' keys as one (a list packet: a row added, gone or changed changes it)
function SendGate.listKey(rows: { { any } }, skip: number?): string
	local out = table.create(#rows)
	for i, r in rows do
		out[i] = SendGate.rowKey(r, skip)
	end
	return table.concat(out, ";")
end

-- Send to `who` now? True (and noted) when the key differs from the last one sent to them or the keep-alive passed.
function SendGate.due(g: Gate, who: any, key: string, now: number): boolean
	local l = g.last[who]
	if l and l.key == key and now - l.at < g.keep then
		return false
	end
	if l then
		l.key, l.at = key, now
	else
		g.last[who] = { key = key, at = now }
	end
	return true
end

-- Forget what was sent to `who` (they left, or the thing the rows are about is gone): the next packet always goes
function SendGate.forget(g: Gate, who: any)
	g.last[who] = nil
end

-- Forget every entry the test says no to (keys of players gone, incidents ended)
function SendGate.keepOnly(g: Gate, keep: (any) -> boolean)
	for who in g.last do
		if not keep(who) then
			g.last[who] = nil
		end
	end
end

function SendGate.size(g: Gate): number
	local n = 0
	for _ in g.last do
		n += 1
	end
	return n
end

return SendGate
