--!strict
-- SoundRules: the Sound path's rules as plain maths (Elemental, 2026-11-21; nate: "I feel like we are missing
-- shapeshifting, sound, energy, magnetism", the Mix pick), so Lune tests what the server (CombatService) and the
-- devices (Fx.SoundFx, Juice) do.
-- * rings: Bassquake's field hits in growing rings. Tick k (1, 2, ...) reaches radius x k / rings (never past the
--   whole radius), and its buildings break out to that ring.
-- * exposure: Echo Pulse's found robots take `value` more damage until `untilT` (robots only). A new pulse never
--   weakens or shortens a mark that is already stronger or longer.
-- * reveal: which robots a device outlines through walls after an Echo Pulse (the caster's and its squad's devices
--   only), at most `max` of them (the preset's cap; Roblox shows 31 Highlights at once), the nearest first.
-- * shake: every Sound hit's camera shake by how near it is and how big (the camera itself drops shakes with Reduce
--   motion or Camera motion Off: CameraController.shake).
-- * loudness: a move's sound row volume is capped (Config.Audio.moveCap) so stacked Sound casts never get
--   ear-splitting; the bus compressor and the duck under big booms do the rest (AudioController).

local SoundRules = {}

export type Mark = { untilT: number, value: number }

-- The radius tick k of a ringed field reaches (k from 1; rings 0 or nil: the whole radius every tick)
function SoundRules.ringRadius(radius: number, k: number, rings: number?): number
	if not rings or rings <= 0 then
		return radius
	end
	return radius * math.clamp(k, 1, rings) / rings
end

-- Mark robot `id` exposed: value more damage until untilT; keeps the stronger value and the later end
function SoundRules.expose(book: { [number]: Mark }, id: number, value: number, untilT: number)
	local m = book[id]
	if m then
		m.value = math.max(m.value, value)
		m.untilT = math.max(m.untilT, untilT)
	else
		book[id] = { untilT = untilT, value = value }
	end
end

-- The damage multiplier on robot `id` now (1 when not exposed)
function SoundRules.exposeMult(book: { [number]: Mark }, id: number, now: number): number
	local m = book[id]
	if m and now < m.untilT then
		return 1 + m.value
	end
	return 1
end

-- Drop the marks that ended
function SoundRules.sweep(book: { [number]: Mark }, now: number)
	for id, m in book do
		if now >= m.untilT then
			book[id] = nil
		end
	end
end

-- The robots to outline: hits { { id, ..., x, y, z } } (CombatResult rows: id first, the spot at 5 to 7), nearest
-- to (x, y, z) first, at most max. Returns their ids.
function SoundRules.revealPick(hits: { { any } }, x: number, y: number, z: number, max: number): { number }
	local list = {}
	for _, h in hits do
		local hx, hy, hz = h[5], h[6], h[7]
		if type(h[1]) == "number" and type(hx) == "number" then
			local dx, dy, dz = hx - x, hy - y, hz - z
			table.insert(list, { id = h[1], d = dx * dx + dy * dy + dz * dz })
		end
	end
	table.sort(list, function(a, b)
		return a.d < b.d
	end)
	local out = {}
	for i = 1, math.min(max, #list) do
		table.insert(out, list[i].id)
	end
	return out
end

-- Whose device outlines an Echo Pulse's robots: the caster's, and a squad mate's
function SoundRules.seesReveal(casterId: number, myId: number, mates: { [number]: boolean }): boolean
	return casterId == myId or mates[casterId] == true
end

-- A Sound hit's camera shake (time, amount) for a hit `dist` studs from the camera's hero: strong up close, fading
-- to nothing at cfg.range; `big` (a super's ring, a shatter) shakes harder and longer
function SoundRules.shake(cfg: any, dist: number, big: boolean): (number, number)
	local base = if big then cfg.big else cfg.hit
	local k = 1 - math.clamp(dist / cfg.range, 0, 1)
	if k <= 0 then
		return 0, 0
	end
	return base[1], base[2] * k
end

-- An Echo Pulse's find for analytics: none, few (1 to 4) or many
function SoundRules.foundBucket(n: number): string
	return if n <= 0 then "none" elseif n <= 4 then "few" else "many"
end

-- A move row's volume under the cap
function SoundRules.volume(row: any, cap: number): number
	return math.min(row.volume or 0, cap)
end

return SoundRules
