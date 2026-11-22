--!strict
-- MinionRules: summoned minions as plain data (nate 2026-11-21 03:08Z approved "Summoned minions (shadow soldiers,
-- plant creatures, bone minions)"; the Nature path's Sproutlings and Elder Treant first, Config.Minions). The server
-- (MinionService) keeps a book of them and steps it ten times a second; devices only draw what it sends (Fx.MinionFx).
--   * admit: the budget. A hero has at most perHero, the server serverCap; a new one past either replaces the
--     caster's own oldest first, and is refused when the server is full of other heroes' minions
--   * spawn: where each one of a brood comes up (a ring round the spot), its health (a share of its hero's) and time
--   * step: rise out of the ground, then pick the nearest robot near it (never farther than leash from its hero),
--     walk to it and bite or slam it every `every` s; with nothing to fight, trot after its hero. It ends when its
--     time runs out, its health is gone, its hero is gone, or it is left twice leash behind
--   * pack: one short row a minion for the wire
-- Pure: no Roblox types, so Lune tests it.

local MinionRules = {}

export type Minion = {
	id: number,
	kind: string,
	kindId: number,
	owner: number, -- the hero's id (its player's user id)
	x: number,
	y: number,
	z: number,
	yaw: number, -- radians, 0 faces -z
	hp: number,
	maxHp: number,
	born: number,
	untilT: number,
	nextAtk: number,
	atk: number, -- attacks so far (devices play one lunge or slam each time it changes)
	target: number?,
	state: number, -- MinionRules.STATE
	ended: string?, -- why it ended: "time", "health", "owner", "leash", "budget"
	coeff: number,
	num: number, -- the ability that raised it (its hits are drawn as that move's)
	key: number?, -- its hero's solo key (EnemyService.soloKey): private runs keep their own minions
	decoy: number?, -- the server's decoy id robots aim at
	-- a swirl round its hero before it fights (Mirror Swirl, the Mimic capstone: Shared.MirrorCopy): until orbitUntil
	-- it circles its hero orbitR studs out at orbitSpin radians a second, the orbitIx-th of orbitN round the ring
	orbitUntil: number?,
	orbitIx: number?,
	orbitN: number?,
	orbitR: number?,
	orbitSpin: number?,
	-- a copy of its hero (Mirror Double, Shared.MirrorCopy): the ability num of its latest copied move and the id it
	-- went for, sent on the wire so devices play that move's cast
	copy: boolean?,
	move: number?,
}

export type Book = { list: { Minion }, nextId: number }

-- what a device draws: 0 idle, 1 walking, 2 attacking, 3 rising out of the ground
MinionRules.STATE = { idle = 0, walk = 1, attack = 2, rise = 3 }
-- why one ended, on the wire (0 still going)
MinionRules.ENDS = { time = 1, health = 2, owner = 3, leash = 4, budget = 5 }

function MinionRules.newBook(): Book
	return { list = {}, nextId = 0 }
end

function MinionRules.countOf(book: Book, owner: number): number
	local n = 0
	for _, m in book.list do
		if m.owner == owner and not m.ended then
			n += 1
		end
	end
	return n
end

local function live(book: Book): number
	local n = 0
	for _, m in book.list do
		if not m.ended then
			n += 1
		end
	end
	return n
end

-- How many of `want` new minions this hero may raise now, and which of its own (oldest first) end to make room.
-- Never evicts another hero's minions.
function MinionRules.admit(book: Book, cfg: any, owner: number, want: number): (number, { Minion })
	local mine = {}
	for _, m in book.list do
		if m.owner == owner and not m.ended then
			table.insert(mine, m)
		end
	end
	table.sort(mine, function(a, b)
		return a.id < b.id
	end)
	local n = math.min(want, cfg.perHero)
	local evict = {}
	local own, total = #mine, live(book)
	local k = 1
	while own + n > cfg.perHero or total + n > cfg.serverCap do
		local oldest = mine[k]
		if not oldest then
			break
		end
		table.insert(evict, oldest)
		k += 1
		own -= 1
		total -= 1
	end
	n = math.max(0, math.min(n, cfg.perHero - own, cfg.serverCap - total))
	return n, evict
end

-- Where the i-th of n comes up round (cx, cz): a ring of `spread` studs (one alone comes up on the spot)
function MinionRules.spot(cx: number, cz: number, i: number, n: number, spread: number): (number, number)
	if n <= 1 then
		return cx, cz
	end
	local a = (i - 1) / n * math.pi * 2
	return cx + math.cos(a) * spread, cz + math.sin(a) * spread
end

-- A new minion. opts: kind, owner, x y z, now, ownerMax (its hero's max health), dur, coeff, num, key
function MinionRules.spawn(book: Book, cfg: any, opts: any): Minion
	local k = cfg.kinds[opts.kind]
	book.nextId += 1
	local hp = math.max(1, math.floor((opts.ownerMax or 100) * k.health + 0.5))
	local m: Minion = {
		id = book.nextId,
		kind = opts.kind,
		kindId = k.id,
		owner = opts.owner,
		x = opts.x,
		y = opts.y,
		z = opts.z,
		yaw = opts.yaw or 0,
		hp = hp,
		maxHp = hp,
		born = opts.now,
		untilT = opts.now + (opts.dur or 10),
		nextAtk = opts.now + k.rise,
		atk = 0,
		target = nil,
		state = MinionRules.STATE.rise,
		ended = nil,
		coeff = opts.coeff or 0,
		num = opts.num or 0,
		key = opts.key,
		decoy = nil,
		copy = opts.copy,
		move = nil,
	}
	table.insert(book.list, m)
	return m
end

local function d2(ax: number, az: number, bx: number, bz: number): number
	local dx, dz = bx - ax, bz - az
	return math.sqrt(dx * dx + dz * dz)
end

local function find(cands: { any }, id: number?): any?
	if not id then
		return nil
	end
	for _, c in cands do
		if c.id == id then
			return c
		end
	end
	return nil
end

-- One step. owner: its hero's position { x, y, z } (nil: gone, Downed or travelling); cands: robots it may hit
-- ({ id, x, y, z, r }); groundY(x, y, z): the ground under a point. Returns the robot it attacks this step, or nil.
function MinionRules.step(
	m: Minion,
	k: any,
	dt: number,
	now: number,
	owner: { x: number, y: number, z: number }?,
	cands: { any },
	groundY: ((number, number, number) -> number)?
): any?
	if m.ended then
		return nil
	end
	if now >= m.untilT then
		m.ended = "time"
		return nil
	end
	if m.hp <= 0 then
		m.ended = "health"
		return nil
	end
	if not owner then
		m.ended = "owner"
		return nil
	end
	local fromOwner = d2(m.x, m.z, owner.x, owner.z)
	if fromOwner > k.leash * 2 then
		m.ended = "leash"
		return nil
	end
	if now < m.born + k.rise then
		m.state = MinionRules.STATE.rise
		return nil
	end
	if m.orbitUntil and now < m.orbitUntil then
		-- the swirl: round and round its hero, the robots near it chasing the ring
		local x, z = MinionRules.orbitAt(m, owner.x, owner.z, now)
		if math.abs(x - m.x) + math.abs(z - m.z) > 1e-3 then
			m.yaw = math.atan2(-(x - m.x), -(z - m.z))
		end
		m.x, m.z = x, z
		if groundY then
			m.y = groundY(m.x, owner.y + 4, m.z)
		end
		m.state = MinionRules.STATE.walk
		return nil
	end
	-- keep the robot it fights while it stays near; else the nearest new one inside aggro and the leash
	local t = find(cands, m.target)
	if t and (d2(m.x, m.z, t.x, t.z) > k.aggro * 1.5 or d2(owner.x, owner.z, t.x, t.z) > k.leash) then
		t = nil
	end
	if not t then
		local best, bestD = nil, k.aggro
		for _, c in cands do
			local d = d2(m.x, m.z, c.x, c.z)
			if d < bestD and d2(owner.x, owner.z, c.x, c.z) <= k.leash then
				best, bestD = c, d
			end
		end
		t = best
	end
	m.target = if t then t.id else nil
	local gx, gz, stop
	if t then
		gx, gz, stop = t.x, t.z, k.reach + (t.r or 2) * 0.5
	else
		gx, gz, stop = owner.x, owner.z, k.follow
	end
	local dist = d2(m.x, m.z, gx, gz)
	if dist > 1e-3 then
		m.yaw = math.atan2(-(gx - m.x), -(gz - m.z))
	end
	local moved = false
	if dist > stop then
		local step = math.min(k.speed * dt, dist - stop)
		m.x += (gx - m.x) / dist * step
		m.z += (gz - m.z) / dist * step
		moved = true
	end
	if groundY then
		m.y = groundY(m.x, m.y + 4, m.z)
	end
	if t and dist <= stop + 0.5 and now >= m.nextAtk then
		m.nextAtk = now + k.every
		m.atk = (m.atk + 1) % 256
		m.state = MinionRules.STATE.attack
		return t
	end
	if m.state == MinionRules.STATE.attack and now < m.nextAtk - k.every + 0.35 then
		return nil -- the attack pose holds a moment
	end
	m.state = if moved then MinionRules.STATE.walk else MinionRules.STATE.idle
	return nil
end

-- Where a swirling minion is at `now` round its hero at (cx, cz)
function MinionRules.orbitAt(m: Minion, cx: number, cz: number, now: number): (number, number)
	local n = math.max(1, m.orbitN or 1)
	local a = ((m.orbitIx or 1) - 1) / n * math.pi * 2 + (now - m.born) * (m.orbitSpin or 3)
	local r = m.orbitR or 6
	return cx + math.cos(a) * r, cz + math.sin(a) * r
end

-- Damage taken (a robot's hit on it). Returns true when that ended it.
function MinionRules.hurt(m: Minion, amount: number): boolean
	if m.ended then
		return false
	end
	m.hp -= math.max(0, amount)
	if m.hp <= 0 then
		m.hp = 0
		m.ended = "health"
		return true
	end
	return false
end

-- Drop the ended ones from the book; returns them
function MinionRules.sweep(book: Book): { Minion }
	local gone = {}
	for i = #book.list, 1, -1 do
		local m = book.list[i]
		if m.ended then
			table.insert(gone, m)
			table.remove(book.list, i)
		end
	end
	return gone
end

-- One wire row: { id, kind, x, y, z, yaw (0-255), health (0-255), state, attacks (0-255), owner, ended (0 = alive) },
-- and for a copy of its hero two more: { ..., move (ability num), target id }
function MinionRules.pack(m: Minion): { number }
	local yaw = math.floor((m.yaw % (math.pi * 2)) / (math.pi * 2) * 256 + 0.5) % 256
	local hp = math.clamp(math.floor(m.hp / math.max(1, m.maxHp) * 255 + 0.5), 0, 255)
	local row = {
		m.id,
		m.kindId,
		math.floor(m.x * 10 + 0.5) / 10,
		math.floor(m.y * 10 + 0.5) / 10,
		math.floor(m.z * 10 + 0.5) / 10,
		yaw,
		hp,
		m.state,
		m.atk,
		m.owner,
		if m.ended then MinionRules.ENDS[m.ended] or 1 else 0,
	}
	if m.copy then
		-- a copy of its hero: its latest copied move (an ability num, 0 none) and the id it went for (0 none)
		table.insert(row, m.move or 0)
		table.insert(row, m.target or 0)
	end
	return row
end

-- The kind's name for an id on the wire (devices)
function MinionRules.kindOf(cfg: any, id: number): (string?, any?)
	for name, k in cfg.kinds do
		if k.id == id then
			return name, k
		end
	end
	return nil, nil
end

return MinionRules
