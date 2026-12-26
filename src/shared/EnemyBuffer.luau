--!strict
-- EnemyBuffer: the Enemy.Delta packet (10 Hz, unreliable). The spec's remote list has no enemy replication
-- line; this is it (Decisions.md, 2026-11-16). Each player gets only the enemies within Net.enemyRelevance.
-- Header 10 bytes: u32 sequence, f32 server time, u16 count. Then 13 bytes per enemy: id u16, x/y/z as
-- signed 16-bit in 0.1 stud steps (covers -3,276 to 3,276, so the whole map and the mission pockets at
-- y = 3,000), health fraction u8, packed u8 = state (3 bits) + typeId (5 bits), flags u8 (Status.BITS:
-- stun, root, slow, lifted, cloak, windup, shield, guard broken), yaw u8 (256 steps, for the robot bodies),
-- extra u8 (EnemySim.EXTRA: aim, rally, disguise, mend, lunge, hooked; 13 bytes each since the 9 new types).
-- After the robots: 2 bytes for each that lost a limb or is getting up (2026-12-25, nate's overhaul doc 3D: which row, u8;
-- its limb byte, u8: Shared.LimbRules bits + 32 while it gets up), so the packet of a whole pack costs what it did. A full
-- packet leaves out its farthest robot for every seven torn ones, never the limbs.
-- The whole relevant list goes every packet, so a lost packet costs nothing.

local EnemyBuffer = {}

local HEADER = 10
local PER = 13
EnemyBuffer.HEADER = HEADER
EnemyBuffer.PER = PER
local TORN = 2 -- bytes for a robot that lost a limb or is getting up
EnemyBuffer.TORN = TORN
EnemyBuffer.RISING = 32

local function i16(value: number): number
	return math.clamp(math.floor(value * 10 + 0.5), -32768, 32767)
end

-- An UnreliableRemoteEvent drops any send over 900 bytes (perf pass 2026-11-18). A packet keeps 40 bytes for
-- the remote's own overhead, so it never holds more than MAX robots (65) whatever the caller asks for.
EnemyBuffer.LIMIT = 900
EnemyBuffer.MARGIN = 40
EnemyBuffer.MAX = (EnemyBuffer.LIMIT - EnemyBuffer.MARGIN - HEADER) // PER

-- Scratch kept across calls (perf pass 2026-11-18: 30 players at 10 Hz made a table per robot per player and
-- a sort closure each): the robots in reach, their squared distances, and their order (indices into both).
-- The output is byte for byte the old encoder's (tests/perf.luau).
local inReach: { any } = {}
local dist2: { number } = {}
local order: { number } = {}
local function closer(a: number, b: number): boolean
	return dist2[a] < dist2[b]
end
-- the fast sort: the distances alone (a plain number sort, no comparator) and which robot has each one. With
-- no two robots in reach at exactly the same distance the order is the only one there is, the old sort's
-- too; on a tie the old comparator sort runs, so even then the bytes match.
local keys: { number } = {}
local owner: { [number]: number } = {}
local function nearestFirst(n: number)
	table.clear(keys)
	table.clear(owner)
	for i = 1, n do
		local d = dist2[i]
		if d ~= d or owner[d] then
			table.sort(order, closer)
			return
		end
		owner[d] = i
		keys[i] = d
	end
	table.sort(keys)
	for i = 1, n do
		order[i] = owner[keys[i]]
	end
end

-- (polish pass 4) the health byte: rounding to the nearest step showed a robot scratched by a light hit as full (its bar
-- stayed hidden: it shows under 0.999) and one at its last sliver as empty while it still stood. Full only when it is
-- whole, empty only when it is down; in between floor, at least 1.
function EnemyBuffer.healthByte(health: number, maxHealth: number): number
	local f = math.clamp(health / math.max(1, maxHealth), 0, 1)
	if f >= 1 then
		return 255
	elseif f <= 0 then
		return 0
	end
	return math.clamp(math.floor(f * 255), 1, 254)
end

-- a robot's limb byte (0: whole and on its feet)
local function limbByte(e: any): number
	local l = e.launch
	return (e.limbs or 0) + (if l and l.rise then 32 else 0)
end

-- enemies: EnemySim list. Only those within `radius` of (px, py, pz), nearest first, at most maxCount (and
-- never more than MAX). key: the player's hero's solo key (EnemySim.sees; a private mission run's phase,
-- Shared.PhaseRules): only robots with the same key are sent (nil, the open world, gets only open-world robots).
function EnemyBuffer.encodeFor(
	sequence: number,
	time: number,
	enemies: { any },
	px: number,
	py: number,
	pz: number,
	radius: number,
	maxCount: number,
	key: number?
): buffer
	local r2 = radius * radius
	local n = 0
	table.clear(order)
	for _, e in enemies do
		if e.alive and e.solo == key then
			local dx, dy, dz = e.x - px, e.y - py, e.z - pz
			local d2 = dx * dx + dy * dy + dz * dz
			if d2 <= r2 then
				n += 1
				inReach[n] = e
				dist2[n] = d2
				order[n] = n
			end
		end
	end
	local cap = math.min(maxCount, EnemyBuffer.MAX)
	if n > cap then
		nearestFirst(n)
	end
	local count = math.min(n, cap)
	local torn = 0
	for i = 1, count do
		if limbByte(inReach[order[i]]) ~= 0 then
			torn += 1
		end
	end
	while torn > 0 and HEADER + PER * count + TORN * torn > EnemyBuffer.LIMIT - EnemyBuffer.MARGIN do
		if limbByte(inReach[order[count]]) ~= 0 then
			torn -= 1
		end
		count -= 1
	end
	local b = buffer.create(HEADER + PER * count + TORN * torn)
	buffer.writeu32(b, 0, sequence % 4294967296)
	buffer.writef32(b, 4, time)
	buffer.writeu16(b, 8, count)
	local offset = HEADER
	for i = 1, count do
		local e = inReach[order[i]]
		buffer.writeu16(b, offset, e.id)
		buffer.writei16(b, offset + 2, i16(e.x))
		buffer.writei16(b, offset + 4, i16(e.y))
		buffer.writei16(b, offset + 6, i16(e.z))
		buffer.writeu8(b, offset + 8, EnemyBuffer.healthByte(e.health, e.maxHealth))
		buffer.writeu8(b, offset + 9, (e.state % 8) + (e.typeId % 32) * 8)
		buffer.writeu8(b, offset + 10, (e.flags or 0) % 256)
		buffer.writeu8(b, offset + 11, math.floor(((e.yaw or 0) % (2 * math.pi)) / (2 * math.pi) * 256) % 256)
		buffer.writeu8(b, offset + 12, (e.extra or 0) % 256)
		offset += PER
	end
	if torn > 0 then
		for i = 1, count do
			local l = limbByte(inReach[order[i]])
			if l ~= 0 then
				buffer.writeu8(b, offset, i)
				buffer.writeu8(b, offset + 1, l % 256)
				offset += TORN
			end
		end
	end
	-- drop the references so a removed robot is not held until the next call
	for i = 1, n do
		inReach[i] = nil
	end
	return b
end

export type Row = {
	id: number,
	x: number,
	y: number,
	z: number,
	health: number,
	state: number,
	typeId: number,
	flags: number,
	yaw: number,
	extra: number,
	limbs: number?, -- the limb byte (nil or 0: whole)
}

function EnemyBuffer.decode(b: buffer): (number, number, { Row })
	local len = buffer.len(b)
	if len < HEADER then
		return 0, 0, {}
	end
	local seq = buffer.readu32(b, 0)
	local time = buffer.readf32(b, 4)
	local count = buffer.readu16(b, 8)
	count = math.min(count, (len - HEADER) // PER)
	local rows = table.create(count)
	local offset = HEADER
	for _ = 1, count do
		local packed = buffer.readu8(b, offset + 9)
		table.insert(rows, {
			id = buffer.readu16(b, offset),
			x = buffer.readi16(b, offset + 2) / 10,
			y = buffer.readi16(b, offset + 4) / 10,
			z = buffer.readi16(b, offset + 6) / 10,
			health = buffer.readu8(b, offset + 8) / 255,
			state = packed % 8,
			typeId = (packed // 8) % 32,
			flags = buffer.readu8(b, offset + 10),
			yaw = buffer.readu8(b, offset + 11) / 256 * 2 * math.pi,
			extra = buffer.readu8(b, offset + 12),
		})
		offset += PER
	end
	while offset + TORN <= len do
		local row = rows[buffer.readu8(b, offset)]
		if row then
			row.limbs = buffer.readu8(b, offset + 1)
		end
		offset += TORN
	end
	return seq, time, rows
end

-- (polish pass 6, perf) decode into `map` (id -> row, cleared first), taking row tables from `spare` before making new
-- ones: the robot renderer hands back the rows of the snapshot it drops, so a 10 Hz stream of up to 65 rows makes no
-- tables once warm. The same rows as decode (tested).
function EnemyBuffer.decodeInto(b: buffer, map: { [number]: Row }, spare: { Row }): (number, number, number)
	table.clear(map)
	local len = buffer.len(b)
	if len < HEADER then
		return 0, 0, 0
	end
	local seq = buffer.readu32(b, 0)
	local time = buffer.readf32(b, 4)
	local count = buffer.readu16(b, 8)
	count = math.min(count, (len - HEADER) // PER)
	local offset = HEADER
	for _ = 1, count do
		local packed = buffer.readu8(b, offset + 9)
		local r: any = table.remove(spare)
		if not r then
			r = {}
		end
		local id = buffer.readu16(b, offset)
		r.id = id
		r.x = buffer.readi16(b, offset + 2) / 10
		r.y = buffer.readi16(b, offset + 4) / 10
		r.z = buffer.readi16(b, offset + 6) / 10
		r.health = buffer.readu8(b, offset + 8) / 255
		r.state = packed % 8
		r.typeId = (packed // 8) % 32
		r.flags = buffer.readu8(b, offset + 10)
		r.yaw = buffer.readu8(b, offset + 11) / 256 * 2 * math.pi
		r.extra = buffer.readu8(b, offset + 12)
		r.limbs = nil
		local old = map[id]
		if old then
			table.insert(spare, old) -- (an id twice in one packet: the last row wins, as decode's map did)
		end
		map[id] = r
		offset += PER
	end
	while offset + TORN <= len do
		local i = buffer.readu8(b, offset)
		if i >= 1 and i <= count then
			local row = map[buffer.readu16(b, HEADER + (i - 1) * PER)]
			if row then
				row.limbs = buffer.readu8(b, offset + 1)
			end
		end
		offset += TORN
	end
	return seq, time, count
end

return EnemyBuffer
