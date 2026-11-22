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
}

export type State = {
	phase: number,
	nextAt: number,
	turn: number, -- attacks thrown so far this phase (they alternate)
	pending: { at: number, attack: Attack }?, -- a telegraph on the floor, landing at `at`
	breakUntil: number,
	broke: { [number]: boolean },
	k: any?, -- the boss script (nil: the prologue's Skylance, Config.Story.opening.boss)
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
	end
	if not st.pending and now >= st.nextAt and now >= st.breakUntil then
		st.turn += 1
		local a = FakeBoss.attack(Config, st.phase, st.turn, bx, bz, hx, hz, u, st.k)
		st.pending = { at = now + a.warn, attack = a }
		st.nextAt = now + a.warn + (a.open or 0) + B(Config, st.k).gap[st.phase]
		table.insert(out, { kind = "warn", attack = a })
	end
	return out
end

-- Skylance may be hurt now (not during a phase break)
function FakeBoss.open(st: State, now: number): boolean
	return now >= st.breakUntil
end

return FakeBoss
