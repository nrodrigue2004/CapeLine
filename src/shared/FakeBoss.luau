--!strict
-- FakeBoss: the prologue's subway fight with Skylance as a real boss fight (nate's playtest 2026-11-21: "Skylance
-- fight is very disappointing"). Plain data and maths so Lune runs it; the fight beat (OpeningService)
-- drives it, sends its telegraphs as Boss.Attack warn and strike events to the hero's device (WorldFx and
-- BossTelegraph draw them, as for the world bosses) and hurts the hero when a strike lands on them.
-- * Skylance keeps its own fast spear-throwing AI the whole fight; on top of it the script adds one telegraphed
--   attack every few seconds, each read clearly before it lands (Config.Story.opening.boss):
--   phase 1 LANCE DASH (a lane drawn from Skylance through the hero: it streaks down it), phase 2 SPEAR RAIN
--   (rings round the hero, one on them) between dashes, with a pair of Spark Drones called in, and phase 3 the
--   CYCLONE (a ring round itself: stay out of melee) and a twin LANCE DASH, faster.
-- * Openings (nate 2026-11-22: "Get a few hits in, teleports behind you ... It's not fun"): a LANCE DASH ends a few
--   studs past the hero with the spear stuck in the floor and a CYCLONE leaves it dizzy; either way it stands
--   still for `open` s taking more damage (OpeningService: stun, EnemyService.expose, an OPENING! word). Its own
--   sidestep is off for the fight, so it never blinks away mid-combo.
-- * A phase break (its health falls past a phase line) is a moment: Skylance can't be hurt for `breakFor` s and
--   shouts its line, the device cuts an impact frame and a name card; the fight ends, as before, when its face
--   cracks to metal (FakeRules: half its health), then the swarm and Lodestar's rescue.
-- Points are { x, z } on the chamber's floor; the server keeps them inside the chamber's walls.
-- * Act 2's boss-lite fights (2026-11-22, Everything Left 303): a mission boss step with `script` runs the same
--   machine on its own table (Config.Story.bossScripts, the same shape as Config.Story.opening.boss): new(Config,
--   now, K) keeps K in the state, and step, attack and phaseOf read it. Each script names its three moves (`ids`:
--   the lane, the circles and the ring) and may keep its boss in place on the lane (`dash.move = false`: a ground
--   wave down the lane, the boss spent where it stood). Without K everything reads the prologue's Skylance.
-- * Act 3's fights (2026-11-22, Everything Left 254, 255): a script with `moves` names its own move list per phase
--   (K.moves[phase], cycled turn by turn) from its `attacks` rows, each row its own shape: a "lines" row is one or
--   more lanes (fanned at the hero or `around` the boss, a `dash` lane carries the boss), a "circles" row drops
--   circles on and round the hero (or `scatter`s them over the boss's floor), a "ring" is round the boss (or
--   `onHero`). `forms` swap phase 1's list every `every` s (Crane's stolen powers, one archetype at a time: a
--   "form" event names it); `cells` (phase 2) and `overload` (phase 3) are read by MissionService (weak points
--   that bring its health down, a slower body that hits harder). A row's `steal` takes a skill off a hero it hits.

local FakeBoss = {}

export type Attack = {
	id: string,
	shape: string, -- "lines", "circles" or "ring" (BossTelegraph shapes)
	warn: number, -- seconds of telegraph
	r: number, -- the circles' and ring's radius
	x: number, -- the centre (the ring's, the lines' start)
	z: number,
	points: { { number } }?, -- circles: centres; lines: directions { dx, dz } (unit)
	length: number?,
	width: number?,
	hurt: number, -- a strike's damage as a fraction of the hero's max health
	dash: { number }?, -- lines: where Skylance ends its dash { x, z }
	open: number?, -- after it lands, Skylance is open this long (stuck or dizzy; hits deal `exposed` times)
	after: boolean?, -- it follows another move (FakeBoss.after): nothing follows it
	steal: number?, -- Act 3: a hero it hits loses one skill for this long (Crane steals it)
}

export type State = {
	phase: number,
	nextAt: number,
	turn: number, -- attacks thrown so far this phase (they alternate)
	pending: { at: number, attack: Attack }?, -- a telegraph on the floor, landing at `at`
	breakUntil: number,
	broke: { [number]: boolean },
	k: any?, -- the boss script (nil: the prologue's Skylance, Config.Story.opening.boss)
	form: number, -- Act 3: the stolen power phase 1 is in (K.forms), 0 before the first
	formAt: number, -- when the next form comes in
	gapMult: number?,
	hurtMult: number?,
	chain: boolean?, -- its moves have an aftermath (FakeBoss.after)
}

local function B(Config: any, K: any?): any
	return K or Config.Story.opening.boss
end

-- The phase for a health fraction (1 to 3)
function FakeBoss.phaseOf(Config: any, frac: number, K: any?): number
	local lines = B(Config, K).phases
	local p = 1
	for i, at in lines do
		if frac <= at + 1e-9 then
			p = i + 1
		end
	end
	return p
end

function FakeBoss.new(Config: any, now: number, K: any?): State
	return {
		phase = 1,
		nextAt = now + B(Config, K).first,
		turn = 0,
		pending = nil,
		breakUntil = 0,
		broke = {},
		k = K,
		form = 0,
		formAt = 0,
		gapMult = nil, -- (2026-12-25) MissionService: a mission boss at its level waits less (Config.Difficulty.script)
		hurtMult = nil,
	}
end

local function unit(dx: number, dz: number): (number, number)
	local m = math.sqrt(dx * dx + dz * dz)
	if m < 1e-3 then
		return 0, 1
	end
	return dx / m, dz / m
end

-- The next attack for this phase and turn, aimed from Skylance (bx, bz) at the hero (hx, hz); u in [0, 1) jitters
function FakeBoss.attack(
	Config: any,
	phase: number,
	turn: number,
	bx: number,
	bz: number,
	hx: number,
	hz: number,
	u: number,
	K: any?
): Attack
	local A = B(Config, K).attacks
	local ids = (K and K.ids) or {}
	local ux, uz = unit(hx - bx, hz - bz)
	local function dash(spread: number?): Attack
		local D = A.dash
		local dirs = {}
		local n = if spread then 2 else 1
		for k = 1, n do
			local a = if spread then (k == 1 and -1 or 1) * math.rad(spread) else 0
			local c, s = math.cos(a), math.sin(a)
			table.insert(dirs, { ux * c - uz * s, ux * s + uz * c })
		end
		local d = dirs[1]
		-- (nate 2026-11-22: "teleports behind you ... It's not fun") the dash ends a few studs past the hero, not
		-- far behind them, and its spear sticks in the floor there: Skylance is stuck, the opening to punish it
		local reach = math.sqrt((hx - bx) ^ 2 + (hz - bz) ^ 2) + (D.past or 0)
		local len = math.clamp(reach, D.min or 0, D.length)
		return {
			id = ids.dash or "LanceDash",
			shape = "lines",
			warn = if phase >= 3 then D.warnFast else D.warn,
			r = D.width / 2,
			x = bx,
			z = bz,
			points = dirs,
			length = len,
			width = D.width,
			hurt = D.hurt,
			-- a script that keeps its boss in place (D.move == false) sends a wave down the lane instead
			dash = if D.move == false then nil else { bx + d[1] * len, bz + d[2] * len },
			open = D.stuck,
		}
	end
	if phase == 1 then
		return dash()
	elseif phase == 2 then
		if turn % 2 == 1 then
			local R = A.rain
			local pts = { { hx, hz } }
			for k = 1, R.count - 1 do
				local a = (k / (R.count - 1) + u) * math.pi * 2
				table.insert(pts, { hx + math.cos(a) * R.spread, hz + math.sin(a) * R.spread })
			end
			return {
				id = ids.rain or "SpearRain",
				shape = "circles",
				warn = R.warn,
				r = R.r,
				x = hx,
				z = hz,
				points = pts,
				hurt = R.hurt,
			}
		end
		return dash()
	end
	if turn % 2 == 1 then
		local C = A.cyclone
		return {
			id = ids.cyclone or "Cyclone",
			shape = "ring",
			warn = C.warn,
			r = C.r,
			x = bx,
			z = bz,
			hurt = C.hurt,
			open = C.dizzy, -- it spins itself dizzy
		}
	end
	return dash(A.dash.spread)
end

-- Act 3: the move list a scripted boss uses now (its form's in phase 1 when it has forms), or nil for a script
-- without `moves` (the three-move scripts above)
function FakeBoss.movesOf(K: any?, st: State): { string }?
	if not K or not K.moves then
		return nil
	end
	local F = K.forms
	if F and st.phase == 1 and st.form > 0 then
		return F.list[st.form].moves
	end
	return K.moves[st.phase] or K.moves[#K.moves]
end

local function turn(ux: number, uz: number, a: number): { number }
	local c, s = math.cos(a), math.sin(a)
	return { ux * c - uz * s, ux * s + uz * c }
end

-- Act 3: one named move (K.attacks[name], its own shape) from the boss (bx, bz) at the hero (hx, hz)
function FakeBoss.build(
	K: any,
	name: string,
	phase: number,
	bx: number,
	bz: number,
	hx: number,
	hz: number,
	u: number
): Attack
	local D = K.attacks[name]
	local ux, uz = unit(hx - bx, hz - bz)
	local a: Attack = {
		id = D.id or name,
		shape = D.shape,
		warn = if phase >= 3 and D.warnFast then D.warnFast else D.warn,
		r = D.r or (D.width or 8) / 2,
		x = bx,
		z = bz,
		hurt = D.hurt,
		open = D.open,
	}
	if D.shape == "lines" then
		local n = D.n or 1
		local dirs = {}
		for k = 1, n do
			local ang = if D.around
				then (k - 1) * math.pi * 2 / n + u * math.pi * 2 / n * (D.jitter or 0)
				else (k - (n + 1) / 2) * math.rad(D.fan or 0)
			table.insert(dirs, turn(ux, uz, ang))
		end
		local len = D.length
		if D.reach then
			-- a lane aimed at the hero ends a few studs past them (never far behind: no teleports)
			local reach = math.sqrt((hx - bx) ^ 2 + (hz - bz) ^ 2) + (D.past or 0)
			len = math.clamp(reach, D.min or 0, D.length)
		end
		a.points, a.length, a.width = dirs, len, D.width
		if D.dash then
			a.dash = { bx + dirs[1][1] * len, bz + dirs[1][2] * len }
		end
	elseif D.shape == "circles" then
		local pts = {}
		local count = D.count or 1
		if D.scatter then
			-- the floor breaking up round the boss: circles spread over its floor, one under the hero
			table.insert(pts, { hx, hz })
			for k = 1, count - 1 do
				local ang = (k / (count - 1) + u) * math.pi * 2
				local rad = D.spread * (0.35 + 0.65 * ((k * 0.618 + u) % 1))
				table.insert(pts, { bx + math.cos(ang) * rad, bz + math.sin(ang) * rad })
			end
		else
			table.insert(pts, { hx, hz })
			for k = 1, count - 1 do
				local ang = (k / math.max(1, count - 1) + u) * math.pi * 2
				table.insert(pts, { hx + math.cos(ang) * D.spread, hz + math.sin(ang) * D.spread })
			end
		end
		a.points, a.x, a.z = pts, hx, hz
	elseif D.shape == "ring" and D.onHero then
		a.x, a.z = hx, hz
	end
	a.steal = D.steal
	return a
end

-- Does a landed attack catch a hero standing at (hx, hz)?
function FakeBoss.hits(a: Attack, hx: number, hz: number): boolean
	if a.shape == "ring" then
		local dx, dz = hx - a.x, hz - a.z
		return dx * dx + dz * dz <= a.r * a.r
	elseif a.shape == "circles" then
		for _, p in a.points or {} do
			local dx, dz = hx - p[1], hz - p[2]
			if dx * dx + dz * dz <= a.r * a.r then
				return true
			end
		end
		return false
	elseif a.shape == "lines" then
		local half = (a.width or 8) / 2
		for _, d in a.points or {} do
			local px, pz = hx - a.x, hz - a.z
			local along = px * d[1] + pz * d[2]
			local side = math.abs(px * d[2] - pz * d[1])
			if along >= 0 and along <= (a.length or 0) and side <= half then
				return true
			end
		end
		return false
	end
	return false
end

-- (nate 2026-12-25: the bosses are "super easy") What follows a landed move from phase 2 on, for a boss whose level has
-- the difficulty curve on it (MissionService sets st.chain; never the prologue): a lane it charged or cracked breaks open
-- along its length a moment later (Config.Story.bossAfter.wake: come at the stuck boss round it, not back down it), and
-- in phase 3 the ground bursts under the hero after a ring (echo: running out of it is not the end of it).
function FakeBoss.after(Config: any, st: State, a: Attack, hx: number, hz: number, u: number): Attack?
	local F = Config.Story.bossAfter
	if not st.chain or not F or st.phase < 2 or a.after then
		return nil
	end
	if a.shape == "lines" and a.points and (a.open or 0) > 0 then
		local W = F.wake
		local d, len = a.points[1], a.length or 0
		local pts = {}
		for k = 1, W.count do
			-- up to `short` of its end: whoever hits the stuck boss from its sides and behind is out of it
			local at = math.max(0, len - W.short) * (k - 0.5) / W.count
			table.insert(pts, { a.x + d[1] * at, a.z + d[2] * at })
		end
		return {
			id = W.id,
			shape = "circles",
			warn = W.warn,
			r = W.r,
			x = pts[1][1],
			z = pts[1][2],
			points = pts,
			hurt = W.hurt,
			after = true,
		}
	elseif a.shape == "ring" and st.phase >= 3 then
		local E = F.echo
		local pts = { { hx, hz } }
		for k = 1, E.count - 1 do
			local ang = (k / math.max(1, E.count - 1) + u) * math.pi * 2
			table.insert(pts, { hx + math.cos(ang) * E.spread, hz + math.sin(ang) * E.spread })
		end
		return {
			id = E.id,
			shape = "circles",
			warn = E.warn,
			r = E.r,
			x = hx,
			z = hz,
			points = pts,
			hurt = E.hurt,
			after = true,
		}
	end
	return nil
end

-- One server tick. frac: Skylance's health fraction; (bx, bz) Skylance, (hx, hz) the hero. Returns what happens
-- now, in order: { kind = "break", phase }, { kind = "warn", attack }, { kind = "strike", attack }
function FakeBoss.step(
	Config: any,
	st: State,
	now: number,
	frac: number,
	bx: number,
	bz: number,
	hx: number,
	hz: number,
	u: number
): { { [string]: any } }
	local out = {}
	local p = FakeBoss.phaseOf(Config, frac, st.k)
	if p > st.phase then
		st.phase = p
		st.turn = 0
		if not st.broke[p] then
			st.broke[p] = true
			st.breakUntil = now + B(Config, st.k).breakFor
			st.pending = nil -- a phase break wipes the floor clean
			st.nextAt = now + B(Config, st.k).breakFor + B(Config, st.k).afterBreak
			table.insert(out, { kind = "break", phase = p })
			return out
		end
	end
	local pend = st.pending
	if pend and now >= pend.at then
		st.pending = nil
		table.insert(out, { kind = "strike", attack = pend.attack })
		-- (2026-12-25) the floor does not stay quiet after it: its lane breaks open, or the ground under you does
		local after = FakeBoss.after(Config, st, pend.attack, hx, hz, u)
		if after then
			st.pending = { at = now + after.warn, attack = after }
			st.nextAt = math.max(st.nextAt, now + after.warn + 0.4)
			table.insert(out, { kind = "warn", attack = after })
		end
	end
	-- Act 3: phase 1 swaps its stolen power every `every` s (a "form" event names the new one)
	local F = st.k and st.k.forms
	if F and st.phase == 1 and now >= st.breakUntil and (st.form == 0 or now >= st.formAt) then
		st.form = st.form % #F.list + 1
		st.formAt = now + F.every
		st.turn = 0
		table.insert(out, { kind = "form", form = st.form })
	end
	if not st.pending and now >= st.nextAt and now >= st.breakUntil then
		st.turn += 1
		local list = FakeBoss.movesOf(st.k, st)
		local a = if list
			then FakeBoss.build(st.k, list[(st.turn - 1) % #list + 1], st.phase, bx, bz, hx, hz, u)
			else FakeBoss.attack(Config, st.phase, st.turn, bx, bz, hx, hz, u, st.k)
		st.pending = { at = now + a.warn, attack = a }
		st.nextAt = now + a.warn + (a.open or 0) + B(Config, st.k).gap[st.phase] * (st.gapMult or 1)
		table.insert(out, { kind = "warn", attack = a })
	end
	return out
end

-- Act 3: the health fraction a cell boss falls to once `broken` of its K.cells weak points are broken (phase 2's
-- span shared out over the cells, the last one taking it just under the next phase line)
function FakeBoss.cellFrac(K: any, broken: number): number
	local C = K.cells
	local hi = K.phases[C.phase - 1] or 1
	local lo = K.phases[C.phase] or 0
	local f = math.clamp(broken / C.count, 0, 1)
	return math.max(0.001, hi - (hi - lo) * f - (if f >= 1 then 0.002 else 0))
end

-- Skylance may be hurt now (not during a phase break)
function FakeBoss.open(st: State, now: number): boolean
	return now >= st.breakUntil
end

-- Should a boss that is untouchable now be made hurtable again? (its phase break is over and no Act 3 cell stands).
-- 2026-11-23 (nate: "im not even damaging skylance"): the servers compared with an open check made at the same
-- instant, so after the first phase break the boss stayed untouchable for good; they ask this every tick instead.
function FakeBoss.reopen(st: State, now: number, untouchable: boolean, cellsLeft: number?): boolean
	return untouchable and FakeBoss.open(st, now) and (cellsLeft or 0) <= 0
end

return FakeBoss
