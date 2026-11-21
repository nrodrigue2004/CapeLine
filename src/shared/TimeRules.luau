--!strict
-- TimeRules: the Time path's rules as plain maths (Mystic, 2026-11-21; nate: "For mystic we can go dark, time,
-- space, reality, soul." Time first), so Lune tests what the server (TimeService, CombatService, EnemySim) and the
-- devices (Fx.TimeFx) do.
-- * trail: every hero's own past, a few seconds of { t, x, y, z, health, key } samples (TimeService fills it at
--   `every` s). Rewind takes the hero back to where it stood `back` seconds ago; a teleport, a respawn, a fast travel
--   or a change of scene or phase on the way breaks the trail, so it never reaches across one.
-- * rewind health: the health it had then, but never less than now and never more than `cap` x max health above
--   now (so a rewind is a capped heal on a cooldown, not a full reset; less when flagged for PvP).
-- * drag zones: Dilation Dome and Zero Hour slow (or stop) the robots' shots inside them. The server's EnemySim moves
--   a shot by dt x dragAt(...), and a device draws the same path from shotKeys (where it slows, where it waits).
-- * stasis: Frozen Moment and Zero Hour bank a share of the damage a frozen robot takes and release it at once.

local TimeRules = {}

export type Sample = { t: number, x: number, y: number, z: number, health: number, key: string }
export type Trail = { list: { Sample }, keep: number, jump: number }
export type Zone = { x: number, y: number, z: number, r: number, untilT: number, mult: number, solo: number? }

-- keep: seconds of samples kept; jump: a gap between two samples longer than this is a teleport (the trail breaks)
function TimeRules.newTrail(keep: number, jump: number): Trail
	return { list = {}, keep = keep, jump = jump }
end

-- The scene and phase the hero is in (a sample from another one is never a rewind target)
function TimeRules.keyOf(scene: string?, phase: number?): string
	return (scene or "") .. "|" .. tostring(phase or 0)
end

-- Add a sample at `t`; older than `keep` drops off. A jump (teleport, respawn) or a new key clears what came before.
function TimeRules.push(trail: Trail, t: number, x: number, y: number, z: number, health: number, key: string)
	local list = trail.list
	local last = list[#list]
	if last then
		local dx, dy, dz = x - last.x, y - last.y, z - last.z
		if last.key ~= key or dx * dx + dy * dy + dz * dz > trail.jump * trail.jump then
			table.clear(list)
		end
	end
	table.insert(list, { t = t, x = x, y = y, z = z, health = health, key = key })
	while #list > 0 and list[1].t < t - trail.keep do
		table.remove(list, 1)
	end
end

function TimeRules.clear(trail: Trail)
	table.clear(trail.list)
end

-- The sample nearest `back` seconds before `now` with the current key (the oldest one there is when the trail is
-- shorter, so a rewind right after a teleport goes back as far as it can); nil with fewer than 2 samples or when
-- the oldest is under `minBack` seconds old (nothing to go back to)
function TimeRules.pick(trail: Trail, now: number, back: number, key: string, minBack: number?): Sample?
	local list = trail.list
	if #list < 2 then
		return nil
	end
	local want = now - back
	local best: Sample? = nil
	for i = #list, 1, -1 do
		local s = list[i]
		if s.key ~= key then
			break
		end
		best = s
		if s.t <= want then
			break
		end
	end
	if not best or now - best.t < (minBack or 0) then
		return nil
	end
	return best
end

-- The health a rewind restores to: what it had then, never below now, never more than cap x maxHealth above now
function TimeRules.rewindHealth(now: number, past: number, maxHealth: number, cap: number): number
	local top = math.min(maxHealth, now + maxHealth * math.max(0, cap))
	return math.max(now, math.min(past, top))
end

---------------------------------------------------------------------------
-- Drag zones (shots crawl or stop)
---------------------------------------------------------------------------

-- The speed share a shot at (x, y, z) moves at, at time `now`: the strongest zone that holds it (1 outside them).
-- solo: the shot's key; a zone stops only shots with its own key (a private run's, like EnemySim's blockers)
function TimeRules.dragAt(
	zones: { Zone },
	x: number,
	y: number,
	z: number,
	now: number,
	solo: number?
): number
	local m = 1
	for _, zn in zones do
		if zn.untilT > now and zn.solo == solo then
			local dx, dy, dz = x - zn.x, y - zn.y, z - zn.z
			if dx * dx + dy * dy + dz * dz <= zn.r * zn.r and zn.mult < m then
				m = zn.mult
			end
		end
	end
	return math.clamp(m, 0, 1)
end

-- Drop zones that ended
function TimeRules.sweep(zones: { Zone }, now: number)
	for i = #zones, 1, -1 do
		if zones[i].untilT <= now then
			table.remove(zones, i)
		end
	end
end

-- A shot's drawn path through the zones: keyframes { t, x, y, z } from now (t = 0 at the muzzle) over its `life`
-- of flying time, stepped like the server (dt), with the points where its speed changes kept, so a device tweens
-- piece by piece. A shot inside a zone that stops time waits at its spot until the zone ends, then flies on.
-- At most `cap` keys (a phone tweens a handful); the last is where its flying time runs out.
function TimeRules.shotKeys(
	zones: { Zone },
	x: number,
	y: number,
	z: number,
	vx: number,
	vy: number,
	vz: number,
	life: number,
	now: number,
	dt: number?,
	cap: number?
): { { number } }
	local step = dt or 1 / 30
	local most = cap or 12
	local keys = { { 0, x, y, z } }
	local flown, t = 0, 0
	local lastMult = TimeRules.dragAt(zones, x, y, z, now, nil)
	local guard = 0
	while flown < life and guard < 2000 do
		guard += 1
		local m = TimeRules.dragAt(zones, x, y, z, now + t, nil)
		if m ~= lastMult then
			table.insert(keys, { t, x, y, z })
			lastMult = m
		end
		x += vx * step * m
		y += vy * step * m
		z += vz * step * m
		flown += step * m
		t += step
	end
	table.insert(keys, { t, x, y, z })
	-- too many changes (a shot through several zones): keep the first and last and an even spread between
	while #keys > most do
		table.remove(keys, math.floor(#keys / 2))
	end
	return keys
end

---------------------------------------------------------------------------
-- Stasis (Frozen Moment, Zero Hour)
---------------------------------------------------------------------------

export type Bank = { total: number, share: number, untilT: number, owner: number }

-- Open (or extend) a robot's bank: hits on it until `untilT` are stored
function TimeRules.bankOpen(
	banks: { [number]: Bank },
	id: number,
	owner: number,
	share: number,
	untilT: number
): (Bank, boolean)
	local b = banks[id]
	if b then
		b.untilT = math.max(b.untilT, untilT)
		b.share = math.max(b.share, share)
		return b, false
	end
	local made = { total = 0, share = share, untilT = untilT, owner = owner }
	banks[id] = made
	return made, true
end

-- Store a hit's damage (nothing outside a bank's window)
function TimeRules.bankHit(banks: { [number]: Bank }, id: number, dealt: number, now: number)
	local b = banks[id]
	if b and now < b.untilT and dealt > 0 and dealt < math.huge then
		b.total += dealt
	end
end

-- Close a bank: the damage released at once (its share of all it stored); nil when there was none
function TimeRules.bankRelease(banks: { [number]: Bank }, id: number): (number, Bank?)
	local b = banks[id]
	banks[id] = nil
	if not b then
		return 0, nil
	end
	return b.total * b.share, b
end

return TimeRules
