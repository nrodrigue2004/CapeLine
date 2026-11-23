--!strict
-- TrialMath: the mobility time trials as pure rules (nate, 2026-11-23, Everything Left 879; Config.Trials).
-- TrialService (server), Controllers.TrialClient and Ui.TrialHud (every device) and the Lune tests share them.
-- * course / index: a course by id or board order; onPad: is a spot on its start pad
-- * passes: did the move from a to b go through a ring (the segment's closest point within its radius)
-- * newRun / step: a run's ring progress from the server's own samples; the finish time is the crossing moment
--   (between two samples, by the fraction along the segment), not the sample after it
-- * pathLength / minTime / plausible: the straight path through the rings and the fastest it could be run at a
--   cap; a faster time is thrown out
-- * medal / pay: the medal for a time (0 none, 1 bronze, 2 silver, 3 gold) and the day's Credits for it (once a UTC
--   day a course; a better medal later the same day pays the difference)
-- * record: a finished time into the save (all-time best, the week's best; true when each is new)
-- * boardScore / boardMs: a time as a weekly board value (biggest is fastest) and back
-- * encode / decode: a ghost (positions at a fixed rate) as short DataStore-safe text: the first spot whole, then
--   each step's change in quarter studs, zigzagged, as base-32 digits in a 64-letter alphabet (the 6th bit says
--   another digit follows), so a step of up to 8 studs on an axis is one or two letters
-- * clean: the save's trials table made safe (repair)

local TrialMath = {}

export type Run = {
	course: string,
	next: number, -- the ring to pass next (1-based); #rings + 1 when finished
	start: number, -- the server time of GO
	last: { number }?, -- the last sample { x, y, z, t }
	finish: number?, -- the finish time (seconds after GO)
	passed: { number }, -- each ring's crossing time (seconds after GO)
	samples: { number }, -- x, y, z, ... at Config.Trials.sample Hz (the ghost)
}

function TrialMath.index(T: any, id: string): number?
	for i, c in T.courses do
		if c.id == id then
			return i
		end
	end
	return nil
end

function TrialMath.course(T: any, id: string): any?
	local i = TrialMath.index(T, id)
	return if i then T.courses[i] else nil
end

-- the course for a mobility pick (one each)
function TrialMath.forPick(T: any, pick: string): any?
	for _, c in T.courses do
		if c.pick == pick then
			return c
		end
	end
	return nil
end

function TrialMath.onPad(T: any, c: any, x: number, y: number, z: number): boolean
	local p = c.pad
	local dx, dz = x - p[1], z - p[3]
	local up = y - p[2]
	return dx * dx + dz * dz <= T.padRadius * T.padRadius and up >= -2 and up <= T.padHeight
end

-- Does the move a -> b pass through the ring (cx, cy, cz, r)? Returns the fraction along it at the closest point.
function TrialMath.passes(
	ax: number,
	ay: number,
	az: number,
	bx: number,
	by: number,
	bz: number,
	ring: { number }
): (boolean, number)
	local cx, cy, cz, r = ring[1], ring[2], ring[3], ring[4]
	local dx, dy, dz = bx - ax, by - ay, bz - az
	local ll = dx * dx + dy * dy + dz * dz
	local f = 0
	if ll > 1e-9 then
		f = math.clamp(((cx - ax) * dx + (cy - ay) * dy + (cz - az) * dz) / ll, 0, 1)
	end
	local px, py, pz = ax + dx * f - cx, ay + dy * f - cy, az + dz * f - cz
	return px * px + py * py + pz * pz <= r * r, f
end

function TrialMath.newRun(id: string, start: number): Run
	return { course = id, next = 1, start = start, last = nil, finish = nil, passed = {}, samples = {} }
end

-- One server sample at server time t. Returns the rings passed by this move (their indexes) and whether it finished.
-- A sample before GO is ignored (the countdown).
function TrialMath.step(T: any, run: Run, x: number, y: number, z: number, t: number): ({ number }, boolean)
	local c = TrialMath.course(T, run.course)
	local got: { number } = {}
	if not c or run.finish or t < run.start then
		return got, false
	end
	if #run.samples < T.ghost.max * 3 then
		table.insert(run.samples, x)
		table.insert(run.samples, y)
		table.insert(run.samples, z)
	end
	local last = run.last
	run.last = { x, y, z, t }
	if not last then
		return got, false
	end
	-- the rings in order: one move may pass more than one (a fast hero, a hitch)
	local ax, ay, az, at = last[1], last[2], last[3], last[4]
	while run.next <= #c.rings do
		local ok, f = TrialMath.passes(ax, ay, az, x, y, z, c.rings[run.next])
		if not ok then
			break
		end
		local when = at + (t - at) * f - run.start
		table.insert(run.passed, when)
		table.insert(got, run.next)
		run.next += 1
		-- the rest of the move goes on from the crossing
		ax, ay, az, at = ax + (x - ax) * f, ay + (y - ay) * f, az + (z - az) * f, at + (t - at) * f
		if run.next > #c.rings then
			run.finish = when
			return got, true
		end
	end
	return got, false
end

-- The straight path from the pad through every ring, in studs
function TrialMath.pathLength(c: any): number
	local px, py, pz = c.pad[1], c.pad[2] + 3, c.pad[3]
	local total = 0
	for _, r in c.rings do
		-- a ring is passed anywhere in its radius: the shortest path only has to touch it
		local d = math.sqrt((r[1] - px) ^ 2 + (r[2] - py) ^ 2 + (r[3] - pz) ^ 2)
		total += math.max(0, d - r[4] * 2)
		px, py, pz = r[1], r[2], r[3]
	end
	return total
end

-- The fastest the course could be run at `cap` studs a second (x the server's tolerance), plus the floor
function TrialMath.minTime(T: any, c: any, cap: number, tolerance: number): number
	return TrialMath.pathLength(c) / math.max(1, cap * tolerance) + T.plausible.floor
end

function TrialMath.plausible(T: any, c: any, seconds: number, cap: number, tolerance: number): boolean
	return seconds == seconds and seconds >= TrialMath.minTime(T, c, cap, tolerance) and seconds <= T.timeout
end

-- 0 none, 1 bronze, 2 silver, 3 gold (medals: { gold, silver, bronze } seconds)
function TrialMath.medal(c: any, seconds: number): number
	local m = c.medals
	if seconds <= m[1] then
		return 3
	elseif seconds <= m[2] then
		return 2
	elseif seconds <= m[3] then
		return 1
	end
	return 0
end

-- The Credits a medal pays today (the day's best medal so far on this course: paid, its UTC day: paidDay).
-- Returns the Credits and the medal now paid for today.
function TrialMath.pay(T: any, medal: number, paid: number, paidDay: number, day: number): (number, number)
	local have = if paidDay == day then paid else 0
	if medal <= have then
		return 0, have
	end
	local before = if have > 0 then T.reward[have] else 0
	return T.reward[medal] - before, medal
end

-- A finished time (milliseconds) into the save's trials table for this week. Returns new all-time best, new week best.
function TrialMath.record(tr: any, id: string, ms: number, week: number): (boolean, boolean)
	if tr.week ~= week then
		tr.week = week
		tr.weekBest = {}
	end
	local best = tr.best[id]
	local newBest = best == nil or ms < best
	if newBest then
		tr.best[id] = ms
	end
	local wb = tr.weekBest[id]
	local newWeek = wb == nil or ms < wb
	if newWeek then
		tr.weekBest[id] = ms
	end
	return newBest, newWeek
end

function TrialMath.boardId(T: any, id: string): string
	return T.board.prefix .. id
end

function TrialMath.boardScore(T: any, ms: number): number
	return math.max(1, math.floor(T.board.base - ms))
end

function TrialMath.boardMs(T: any, score: number): number
	return math.max(0, T.board.base - score)
end

-- "1:02.3" from seconds
function TrialMath.clock(seconds: number): string
	local s = math.max(0, seconds)
	local m = math.floor(s / 60)
	return string.format("%d:%04.1f", m, s - m * 60)
end

---------------------------------------------------------------------------
-- Ghosts
---------------------------------------------------------------------------

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local ENC: { string } = {}
local DEC: { [number]: number } = {}
for i = 1, 64 do
	local ch = string.sub(ALPHABET, i, i)
	ENC[i - 1] = ch
	DEC[string.byte(ch)] = i - 1
end
local WHOLE = 2 ^ 23 -- the first spot: 4 letters (24 bits) an axis, offset so it is never negative

local function putWhole(out: { string }, v: number)
	local n = math.clamp(math.floor(v + 0.5) + WHOLE, 0, 2 ^ 24 - 1)
	for k = 3, 0, -1 do
		table.insert(out, ENC[(n // (64 ^ k)) % 64])
	end
end

local function putDelta(out: { string }, d: number)
	local z = if d >= 0 then d * 2 else -d * 2 - 1 -- zigzag: small either way stays small
	repeat
		local digit = z % 32
		z = z // 32
		table.insert(out, ENC[digit + (if z > 0 then 32 else 0)])
	until z == 0
end

-- samples: x, y, z, ... (flat); rate: samples a second. Returns the text ("" for none).
function TrialMath.encode(T: any, samples: { number }, rate: number): string
	local n = #samples // 3
	if n == 0 then
		return ""
	end
	local q = T.ghost.quant
	local out: { string } = { ENC[math.clamp(math.floor(rate + 0.5), 1, 63)] }
	local px, py, pz = 0, 0, 0
	for i = 0, math.min(n, T.ghost.max) - 1 do
		local x = math.floor(samples[i * 3 + 1] / q + 0.5)
		local y = math.floor(samples[i * 3 + 2] / q + 0.5)
		local z = math.floor(samples[i * 3 + 3] / q + 0.5)
		if i == 0 then
			putWhole(out, x)
			putWhole(out, y)
			putWhole(out, z)
		else
			putDelta(out, x - px)
			putDelta(out, y - py)
			putDelta(out, z - pz)
		end
		px, py, pz = x, y, z
	end
	return table.concat(out)
end

-- Back to flat x, y, z samples and the rate; nil for bad text
function TrialMath.decode(T: any, text: string): ({ number }?, number)
	if type(text) ~= "string" or #text < 13 then
		return nil, 0
	end
	local q = T.ghost.quant
	local pos = 1
	local function letter(): number?
		local b = string.byte(text, pos)
		pos += 1
		return if b then DEC[b] else nil
	end
	local rate = letter()
	if not rate or rate < 1 then
		return nil, 0
	end
	local function whole(): number?
		local n = 0
		for _ = 1, 4 do
			local v = letter()
			if not v then
				return nil
			end
			n = n * 64 + v
		end
		return n - WHOLE
	end
	local function delta(): number?
		local z, mul = 0, 1
		for _ = 1, 6 do
			local v = letter()
			if not v then
				return nil
			end
			z += (v % 32) * mul
			mul *= 32
			if v < 32 then
				return if z % 2 == 0 then z // 2 else -(z + 1) // 2
			end
		end
		return nil
	end
	local x, y, z = whole(), whole(), whole()
	if not x or not y or not z then
		return nil, 0
	end
	local out = { x * q, y * q, z * q }
	while pos <= #text and #out < T.ghost.max * 3 do
		local dx, dy, dz = delta(), delta(), delta()
		if not dx or not dy or not dz then
			return nil, 0
		end
		x, y, z = x + dx, y + dy, z + dz
		table.insert(out, x * q)
		table.insert(out, y * q)
		table.insert(out, z * q)
	end
	return out, rate
end

-- A ghost's spot at t seconds after GO (flat samples at rate), eased between samples; nil past its end
function TrialMath.ghostAt(samples: { number }, rate: number, t: number): (number?, number, number)
	local n = #samples // 3
	if n == 0 or t < 0 then
		return nil, 0, 0
	end
	local f = t * rate
	local i = math.floor(f)
	if i >= n - 1 then
		return nil, 0, 0
	end
	local k = f - i
	local a, b = i * 3, (i + 1) * 3
	return samples[a + 1] + (samples[b + 1] - samples[a + 1]) * k,
		samples[a + 2] + (samples[b + 2] - samples[a + 2]) * k,
		samples[a + 3] + (samples[b + 3] - samples[a + 3]) * k
end

---------------------------------------------------------------------------
-- The save (profile.trials, save v22)
---------------------------------------------------------------------------

-- best / weekBest: [course id] = ms; ghost: [course id] = text; paid: [course id] = the medal paid today;
-- paidDay: [course id] = its UTC day; week: the week weekBest counts
function TrialMath.blank(): { [string]: any }
	return { best = {}, weekBest = {}, ghost = {}, paid = {}, paidDay = {}, week = 0 }
end

local function cleanMap(T: any, m: any, lo: number, hi: number): { [string]: number }
	local out = {}
	if type(m) == "table" then
		for _, c in T.courses do
			local v = m[c.id]
			if type(v) == "number" and v == v and v >= lo and v <= hi then
				out[c.id] = math.floor(v)
			end
		end
	end
	return out
end

function TrialMath.clean(T: any, tr: any): { [string]: any }
	local src = if type(tr) == "table" then tr else {}
	local out = TrialMath.blank()
	local maxMs = T.timeout * 1000
	out.best = cleanMap(T, src.best, 1, maxMs)
	out.weekBest = cleanMap(T, src.weekBest, 1, maxMs)
	out.paid = cleanMap(T, src.paid, 0, 3)
	out.paidDay = cleanMap(T, src.paidDay, 0, 2 ^ 31)
	out.week = if type(src.week) == "number" and src.week == src.week
		then math.clamp(math.floor(src.week), 0, 2 ^ 31)
		else 0
	-- a ghost: only the alphabet, and no longer than its sample cap allows
	local cap = 1 + 12 + T.ghost.max * 3 * 6
	if type(src.ghost) == "table" then
		for _, c in T.courses do
			local g = src.ghost[c.id]
			if type(g) == "string" and #g <= cap and string.find(g, "^[%w%-_]+$") then
				out.ghost[c.id] = g
			end
		end
	end
	return out
end

return TrialMath
