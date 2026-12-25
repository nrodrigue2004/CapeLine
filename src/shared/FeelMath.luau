--!strict
-- FeelMath: the feel moves' rules (nate, 2026-11-23, Everything Left 879; Config.Move.feel): the power slide, the
-- landing roll, the wall kick-jump, the ledge vault (everyone's), the ground-pound bounce (Leaping), the dolphin
-- leap (Super-speed) and the lamp-post swing (Acrobat). MoveController plays them; MoveMath.speedCap and the tests
-- read `speeds` so the server's check (MoveCheck, MoveGuard) always has room for them.
-- Pure: plain numbers and the config table, no Roblox types, so Lune tests read it.

local FeelMath = {}

local function len2(x: number, z: number): number
	return math.sqrt(x * x + z * z)
end

-- Is this feel move this pick's? (a move with no `picks` list is everyone's)
function FeelMath.has(cfg: any, move: string, pick: string): boolean
	local f = cfg.feel and cfg.feel[move]
	if not f then
		return false
	end
	return f.picks == nil or table.find(f.picks, pick) ~= nil
end

-- The fastest a pick runs on the ground (its own cap, or everyone's run cap)
local function runTop(cfg: any, pick: string): number
	local m = cfg.mobility[pick]
	local top = cfg.caps.run
	if pick == "speed" and m then
		top = math.max(top, m.sprint or 0)
	elseif pick == "acrobat" and m then
		top = math.max(top, m.run or 0, cfg.sprint.speed)
	end
	return top
end
FeelMath.runTop = runTop

---------------------------------------------------------------------------
-- Power slide
---------------------------------------------------------------------------

-- May a slide start? flat: the flat run speed; sprinting: Boost held (or the touch stick at its edge)
function FeelMath.slideCan(
	cfg: any,
	pick: string,
	flat: number,
	sprinting: boolean,
	sinceLast: number
): boolean
	local S = cfg.feel.slide
	if sinceLast < S.cooldown or flat < S.minSpeed then
		return false
	end
	-- Super-speed's run is its sprint: fast is enough; everyone else needs the sprint held
	return sprinting or pick == "speed"
end

-- The speed a slide starts at: `boost` x the entry, at most `add` more, never past the pick's top run plus `add`
-- (nor its own cap); never slower than the entry
function FeelMath.slideStart(cfg: any, pick: string, entry: number): number
	local S = cfg.feel.slide
	local top = runTop(cfg, pick)
	local m = cfg.mobility[pick]
	-- a pick with its own flat cap (Super-speed) never slides past it: at its top sprint the slide only keeps it
	local ceiling = math.min(top + S.add, math.max(top, if m and m.cap then m.cap else math.huge))
	return math.max(entry, math.min(entry * S.boost, entry + S.add, ceiling))
end

-- One slide step: speed after dt at t s into the slide; covered: a roof lower than headroom above (keep sliding).
-- Returns the speed and whether the slide is over.
function FeelMath.slideStep(
	cfg: any,
	speed: number,
	t: number,
	covered: boolean,
	dt: number
): (number, boolean)
	local S = cfg.feel.slide
	if t >= S.hold then
		speed = math.max(0, speed - S.drag * dt)
	end
	if covered then
		return math.max(speed, S.endSpeed), t >= S.maxTime
	end
	return speed, t >= S.time or speed < S.endSpeed
end

-- The hop out of a slide: the slide's flat velocity kept (plus `add` along it) and `up`
function FeelMath.slideJump(cfg: any, vx: number, vz: number): (number, number, number)
	local J = cfg.feel.slide.jump
	local l = len2(vx, vz)
	if l < 1e-3 then
		return 0, J.up, 0
	end
	local k = (l * J.keep + J.add) / l
	return vx * k, J.up, vz * k
end

---------------------------------------------------------------------------
-- Landing roll
---------------------------------------------------------------------------

-- Does this landing roll? fall: studs/s down; flat: flat speed; stick: how far the stick is pushed (0..1);
-- tapped: Leap was tapped near the ground (or just after touching down)
function FeelMath.rollCan(cfg: any, fall: number, flat: number, stick: number, tapped: boolean): boolean
	local R = cfg.feel.roll
	if flat < R.minFlat then
		return false
	end
	if tapped then
		return fall >= R.tapFall
	end
	return fall >= R.minFall and stick >= R.stick
end

-- The roll's flat speed t s in: from keep x the landing speed (at most max) easing to the run speed
function FeelMath.rollSpeed(cfg: any, flat: number, run: number, t: number): number
	local R = cfg.feel.roll
	local from = math.min(flat * R.keep, R.max)
	local u = math.clamp(t / R.time, 0, 1)
	u = u * u
	return from + (math.min(math.max(run, from * (R.carry or 0)), from) - from) * u
end

---------------------------------------------------------------------------
-- Wall kick-jump
---------------------------------------------------------------------------

-- May the hero kick off a wall now? kicks: in a row since the ground; sinceAir: s since leaving the ground;
-- sinceKick: s since the last kick
function FeelMath.kickCan(cfg: any, kicks: number, sinceAir: number, sinceKick: number): boolean
	local K = cfg.feel.kick
	return kicks < K.max and sinceAir >= K.minAir and sinceKick >= K.gap
end

-- The kick's velocity off a wall with flat normal (nx, nz) (pointing out of the wall), from velocity (vx, vz):
-- out and up, keeping `keep` of the speed along the wall. up, out: the pick's own numbers (default the basic kick)
function FeelMath.kickLaunch(
	cfg: any,
	nx: number,
	nz: number,
	vx: number,
	vz: number,
	up: number?,
	out: number?
): (number, number, number)
	local K = cfg.feel.kick
	local nl = len2(nx, nz)
	if nl < 1e-3 then
		return vx, up or K.up, vz
	end
	nx, nz = nx / nl, nz / nl
	local into = vx * nx + vz * nz
	local ax, az = vx - nx * into, vz - nz * into -- along the wall
	local o = out or K.out
	return nx * o + ax * K.keep, up or K.up, nz * o + az * K.keep
end

---------------------------------------------------------------------------
-- Ledge vault
---------------------------------------------------------------------------

-- What to do at an obstacle: footY the hero's feet, topY the obstacle's top, beyondY the ground `depth` studs past
-- its near face (nil: none within `drop` below the top, or blocked), speed the flat run speed.
-- Returns "over", "onto" or nil (too low: the Humanoid steps it; too high or too slow: nothing).
function FeelMath.vaultKind(cfg: any, footY: number, topY: number, beyondY: number?, speed: number): string?
	local V = cfg.feel.vault
	local rise = topY - footY
	if speed < V.minSpeed or rise < V.low or rise > V.high then
		return nil
	end
	if beyondY and topY - beyondY >= V.low * 0.5 and topY - beyondY <= V.drop then
		return "over" -- a thin thing (a car, a railing): over it onto the ground past it
	end
	return "onto"
end

-- The vault's arc: its height above the start (clear over the top) and its time, and the speed it leaves at
-- dist: the studs across (2026-12-25: at travel speed the vault passes as fast as the run, so it never stops it)
function FeelMath.vaultArc(
	cfg: any,
	footY: number,
	topY: number,
	speed: number,
	dist: number?
): (number, number, number)
	local V = cfg.feel.vault
	local time = V.time
	if dist then
		time = math.clamp(dist / math.max(speed, 1) * 1.5, V.least, V.time)
	end
	return topY - footY + V.clear, time, math.max(speed, V.exit)
end

---------------------------------------------------------------------------
-- Ground-pound bounce (Leaping)
---------------------------------------------------------------------------

-- Does a Leap pressed `since` s after the landing (negative: before it) bounce? The landing was a pound, or a
-- fall at `fall` studs/s. Returns ok and whether it was a perfect one.
function FeelMath.bounceCan(cfg: any, since: number, pound: boolean, fall: number): (boolean, boolean)
	local B = cfg.feel.bounce
	if not pound and fall < B.diveFall then
		return false, false
	end
	if since < -B.early or since > B.window then
		return false, false
	end
	return true, math.abs(since) <= B.perfect
end

-- The bounce's up speed: chain is the bounces in a row before this one (0 for the first)
function FeelMath.bounceUp(cfg: any, chain: number, perfect: boolean): number
	local B = cfg.feel.bounce
	local up = B.up[math.clamp(chain + 1, 1, #B.up)]
	return up + (if perfect then B.perfectAdd else 0)
end

-- The next chain count: on if the last bounce was within chainGap s, else back to the first
function FeelMath.chainStep(gap: number, chain: number, since: number, most: number): number
	if since > gap then
		return 0
	end
	return math.min(chain + 1, most)
end

---------------------------------------------------------------------------
-- Dolphin leap (Super-speed)
---------------------------------------------------------------------------

-- May the hero leap out? depth: studs below the water's top; flat: the swim's flat speed; swim: the swim speed
function FeelMath.dolphinCan(cfg: any, depth: number, flat: number, swim: number, sinceLast: number): boolean
	local D = cfg.feel.dolphin
	return depth >= 0 and depth <= D.surface and flat >= swim * D.minShare and sinceLast >= D.cooldown
end

-- The leap: along the flat direction (dx, dz) at flat x the swim speed, up `up` plus chainAdd a leap in a row
function FeelMath.dolphinLaunch(
	cfg: any,
	dx: number,
	dz: number,
	swim: number,
	chain: number
): (number, number, number)
	local D = cfg.feel.dolphin
	local l = len2(dx, dz)
	if l < 1e-3 then
		dx, dz, l = 0, -1, 1
	end
	local f = swim * D.flat / l
	return dx * f, D.up + D.chainAdd * math.clamp(chain, 0, D.chainMax), dz * f
end

---------------------------------------------------------------------------
-- Lamp-post swing (Acrobat)
---------------------------------------------------------------------------

-- Catch a pole at (qx, qz) from (px, pz) moving (vx, vz)? Returns ok, the orbit radius, the spin way (+1 or -1:
-- +1: the angle atan2(z, x) round the pole grows), the start angle and the angular speed (radians a second).
function FeelMath.poleCatch(
	cfg: any,
	px: number,
	pz: number,
	qx: number,
	qz: number,
	vx: number,
	vz: number
): (boolean, number, number, number, number)
	local P = cfg.feel.pole
	local rx, rz = px - qx, pz - qz
	local d = len2(rx, rz)
	local speed = len2(vx, vz)
	if d > P.reach or d < 1e-3 or speed < P.minSpeed then
		return false, 0, 0, 0, 0
	end
	local radius = math.clamp(d, P.radius[1], P.radius[2])
	-- which way round the pole the run carries: the angle atan2(z, x) grows when (r x v) in the x-z plane is positive
	local cross = rx * vz - rz * vx
	local way = if cross >= 0 then 1 else -1
	-- moving away from the pole already (past it): too late to catch
	if (rx * vx + rz * vz) / (d * speed) > 0.7 then
		return false, 0, 0, 0, 0
	end
	local w = math.max(speed / radius, math.rad(P.spinMin))
	return true, radius, way, math.atan2(rz, rx), w
end

-- Where the swing is: the angle `turned` radians on from `start` going `way` round (qx, qz) at radius. Returns the
-- position (x, z) and the tangent (the way of travel, unit x, z)
function FeelMath.polePoint(
	qx: number,
	qz: number,
	radius: number,
	start: number,
	way: number,
	turned: number
): (number, number, number, number)
	local a = start + way * turned
	local cx, sz = math.cos(a), math.sin(a)
	-- d/da of (cos a, sin a) is (-sin a, cos a); going `way` round
	return qx + cx * radius, qz + sz * radius, -sz * way, cx * way
end

-- Let go now? turned: radians swung; leapHeld; the stick (wx, wz) and the tangent (tx, tz)
function FeelMath.poleRelease(
	cfg: any,
	turned: number,
	leapHeld: boolean,
	wx: number,
	wz: number,
	tx: number,
	tz: number
): boolean
	local P = cfg.feel.pole
	local deg = math.deg(turned)
	if deg >= P.turn[2] then
		return true
	end
	if deg < P.turn[1] then
		return false
	end
	if not leapHeld then
		return true
	end
	local wl = len2(wx, wz)
	return wl > 0.3 and (wx * tx + wz * tz) / wl >= 0.92
end

-- The fling: along the tangent at fling x the entry speed plus add, never past cap, and up
function FeelMath.poleFling(
	cfg: any,
	tx: number,
	tz: number,
	entry: number,
	cap: number
): (number, number, number)
	local P = cfg.feel.pole
	local s = math.min(entry * P.fling + P.add, cap)
	return tx * s, P.up, tz * s
end

---------------------------------------------------------------------------
-- The speeds (for the server's cap and the tests)
---------------------------------------------------------------------------

-- The fastest each feel move this pick has goes (studs a second, the full 3D speed)
function FeelMath.speeds(cfg: any, pick: string): { [string]: number }
	local F = cfg.feel
	local out = {}
	local m = cfg.mobility[pick] or {}
	local slide = FeelMath.slideStart(cfg, pick, runTop(cfg, pick))
	out.slide = slide
	local jx, jy = FeelMath.slideJump(cfg, slide, 0)
	out.slideJump = math.sqrt(jx * jx + jy * jy)
	out.roll = F.roll.max
	out.kick = math.sqrt(F.kick.out * F.kick.out + F.kick.up * F.kick.up) + F.kick.keep * runTop(cfg, pick)
	local h, t, exit = FeelMath.vaultArc(cfg, 0, F.vault.high, runTop(cfg, pick))
	out.vault = math.max(exit, (F.vault.reach + F.vault.depth) / t, 4 * h / t)
	if FeelMath.has(cfg, "bounce", pick) then
		local up = F.bounce.up[#F.bounce.up] + F.bounce.perfectAdd
		local flat = (m.air and m.air.max or 40) * F.bounce.keep
		out.bounce = math.sqrt(up * up + flat * flat)
	end
	if FeelMath.has(cfg, "dolphin", pick) then
		local swim = m.swim or cfg.swim.base
		local dx, dy = FeelMath.dolphinLaunch(cfg, 1, 0, swim, F.dolphin.chainMax)
		out.dolphin = math.sqrt(dx * dx + dy * dy)
	end
	if FeelMath.has(cfg, "pole", pick) then
		local cap = m.cap or cfg.caps.run
		local fx, fy = FeelMath.poleFling(cfg, 1, 0, cap, cap)
		out.pole = math.sqrt(fx * fx + fy * fy)
		-- the orbit itself: the fastest run round the smallest radius
		out.poleSpin = math.max(runTop(cfg, pick), math.rad(F.pole.spinMin) * F.pole.radius[2])
	end
	return out
end

return FeelMath
