--!strict
-- PowerClash: two big attacks that meet lock both fighters, both push, the loser goes through a building (nate's
-- overhaul doc 3D, 2026-12-25). Pure: the server runs one Duel a clash and the devices draw the bar from what it sends;
-- numbers in Config.Brawl.clash.
-- Fair by design: a press counts at most `rate` a second (a macro pushes no harder than a thumb), holding the button
-- counts nearly as much (Settings > Accessibility, a pad's trigger, a tired hand), a robot or an enemy hero pushes at a
-- steady rate that falls with its health, and the same pair or the same fighter cannot clash again for a while.

local PowerClash = {}

export type Side = {
	id: number, -- a hero's id, or a robot's as -id
	ai: { rate: number, wobble: number }?, -- a robot's push
	push: number,
	tokens: number,
	holding: boolean,
	pressed: number, -- presses that counted
}
export type Duel = { a: Side, b: Side, started: number, last: number, seed: number, done: string? }
export type Book = { recent: { Hit }, pair: { [string]: number }, own: { [number]: number } }
export type Hit = {
	id: number,
	x: number,
	y: number,
	z: number,
	dx: number,
	dz: number,
	t: number,
	key: number?, -- the phase or story it belongs to
	target: number?, -- who it was aimed at (an id as in Side)
}

function PowerClash.book(): Book
	return { recent = {}, pair = {}, own = {} }
end

local function pairKey(a: number, b: number): string
	return if a < b then a .. ":" .. b else b .. ":" .. a
end

-- May these two clash now?
function PowerClash.ready(C: any, book: Book, a: number, b: number, now: number): boolean
	return now - (book.pair[pairKey(a, b)] or -math.huge) >= C.pairCooldown
		and now - (book.own[a] or -math.huge) >= C.cooldown
		and now - (book.own[b] or -math.huge) >= C.cooldown
end

function PowerClash.began(book: Book, a: number, b: number, now: number)
	book.pair[pairKey(a, b)] = now
	book.own[a], book.own[b] = now, now
end

function PowerClash.forget(book: Book, id: number)
	book.own[id] = nil
	for i = #book.recent, 1, -1 do
		if book.recent[i].id == id then
			table.remove(book.recent, i)
		end
	end
	for key in table.clone(book.pair) do
		if string.find(":" .. key .. ":", ":" .. id .. ":", 1, true) then
			book.pair[key] = nil
		end
	end
end

-- A big attack went off. Returns the other fighter's attack it meets (theirs at this one, this one at them, inside the
-- window and the reach), or nil. can(a, b): may these two fight at all (PvP's own rules)
function PowerClash.note(C: any, book: Book, hit: Hit, can: ((number, number) -> boolean)?): Hit?
	for i = #book.recent, 1, -1 do
		if hit.t - book.recent[i].t > C.window or book.recent[i].id == hit.id then
			table.remove(book.recent, i)
		end
	end
	for i, o in book.recent do
		local dx, dz = o.x - hit.x, o.z - hit.z
		local d = math.sqrt(dx * dx + dz * dz)
		local facing = d < 1
			or ((hit.dx * dx + hit.dz * dz) / d > 0.5 and (o.dx * -dx + o.dz * -dz) / d > 0.5)
		if
			o.key == hit.key
			and d <= C.reach
			and math.abs(o.y - hit.y) <= C.reach * 0.6
			and facing
			and PowerClash.ready(C, book, hit.id, o.id, hit.t)
			and (not can or can(hit.id, o.id))
		then
			table.remove(book.recent, i)
			return o
		end
	end
	table.insert(book.recent, hit)
	return nil
end

local function side(id: number, ai: { rate: number, wobble: number }?, C: any): Side
	return { id = id, ai = ai, push = 0, tokens = C.rate * 0.25, holding = false, pressed = 0 }
end

function PowerClash.new(
	C: any,
	a: number,
	b: number,
	now: number,
	aiA: { rate: number, wobble: number }?,
	aiB: { rate: number, wobble: number }?
): Duel
	return {
		a = side(a, aiA, C),
		b = side(b, aiB, C),
		started = now,
		last = now,
		seed = (a * 7919 + b * 104729) % 1000,
		done = nil,
	}
end

-- A robot's or an enemy hero's push. health: its share left; tier: "elite", "rival" or nil
function PowerClash.ai(C: any, health: number, tier: string?): { rate: number, wobble: number }
	local A = C.ai
	return {
		rate = math.max(
			1,
			A.base + A.hurt * (1 - math.clamp(health, 0, 1)) + (if tier then A[tier] or 0 else 0)
		),
		wobble = A.wobble,
	}
end

local function sideOf(d: Duel, id: number): Side?
	return if d.a.id == id then d.a elseif d.b.id == id then d.b else nil
end

-- A press. True when it counted (the bucket had room: at most `rate` a second)
function PowerClash.press(_C: any, d: Duel, id: number): boolean
	local s = sideOf(d, id)
	if not s or s.ai or d.done or s.tokens < 1 then
		return false
	end
	s.tokens -= 1
	s.push += 1
	s.pressed += 1
	return true
end

function PowerClash.hold(d: Duel, id: number, on: boolean)
	local s = sideOf(d, id)
	if s and not s.ai then
		s.holding = on
	end
end

-- Move the clash on. Returns the outcome once: "a", "b" (who won) or "draw"
function PowerClash.step(C: any, d: Duel, now: number): string?
	if d.done then
		return nil
	end
	local dt = math.clamp(now - d.last, 0, 0.25)
	d.last = now
	for i, s in { d.a, d.b } do
		if s.ai then
			local w = math.sin((now - d.started) * 3.1 + d.seed + i) * s.ai.wobble
			s.push += math.max(0, s.ai.rate + w) * dt
		else
			-- (a held button and presses share the same bucket: both at once are worth no more than the cap)
			s.tokens = math.min(C.rate * 0.25, s.tokens + C.rate * dt)
			if s.holding then
				local got = math.min(s.tokens, C.hold * dt)
				s.tokens -= got
				s.push += got
			end
		end
	end
	local lead = d.a.push - d.b.push
	local over = now - d.started >= C.time
	if math.abs(lead) >= C.lead then
		d.done = if lead > 0 then "a" else "b"
	elseif over then
		d.done = if math.abs(lead) <= C.edge then "draw" elseif lead > 0 then "a" else "b"
	end
	return d.done
end

-- The bar: 0 all b's, 1 all a's
function PowerClash.bar(C: any, d: Duel): number
	return math.clamp(0.5 + (d.a.push - d.b.push) / (2 * C.lead), 0, 1)
end

return PowerClash
