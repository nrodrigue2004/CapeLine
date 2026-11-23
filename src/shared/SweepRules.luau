--!strict
-- SweepRules: held beams and breaths (nate 2026-11-23, Everything Left 886: "add a heat ray vision ... and a frost
-- breath ... abilities"). Searing Gaze (Fire) and Rime Breath (Frost) carry `sweep` in Config.Abilities: the key
-- down starts them, the camera's aim steers them while held and the key up (or the row's `hold`) ends them.
-- Config.Combat.sweep holds the numbers. The same sums run on the server (CombatService, which owns every hit,
-- burn, freeze, cut and ice patch) and on the caster's device (CombatClient's prediction, the HUD's heat meter).
-- * the heat meter: rises while the beam is on, cools after a short pause; at the top the eyes overheat and the
--   power locks for a while (heatStep, canStart, overheated, meter)
-- * steering: the beam swings toward the aim at most turnRate degrees a second (turn)
-- * caps: a token bucket a second (budget), live counts per hero and on the server (room), spots never too close
--   (spotFree)
-- * Rime Breath's chill: seconds in the breath build up to a freeze; out of it the chill fades (chill, fade); a
--   hard hit on a frozen robot shatters it (shatters)
-- * the mouth: a little under the eye point (mouth)
-- Pure: no Roblox types, so Lune tests it.

local SweepRules = {}

export type Heat = { v: number, t: number, on: boolean, offAt: number, lockUntil: number }
export type Bucket = { t: number, n: number }

-- "heat", "frost" or nil: is this row a held beam or breath?
function SweepRules.kind(row: any?): string?
	local k = row and row.sweep
	return if k == "heat" or k == "frost" then k else nil
end

-- A fresh meter (cold, unlocked)
function SweepRules.newHeat(now: number): Heat
	return { v = 0, t = now, on = false, offAt = -math.huge, lockUntil = -math.huge }
end

-- The meter after dt seconds: +rise a second while on; off, it waits coolDelay after offAt and then cools at
-- `cool` a second (only the part of dt past the delay counts). Clamped to 0..max.
function SweepRules.heatStep(H: any, v: number, dt: number, on: boolean, sinceOff: number): number
	if dt <= 0 then
		return math.clamp(v, 0, H.max)
	end
	if on then
		return math.clamp(v + H.rise * dt, 0, H.max)
	end
	local cooling = math.clamp(sinceOff - H.coolDelay, 0, dt)
	return math.clamp(v - H.cool * cooling, 0, H.max)
end

-- Bring a meter up to `now` (in place) and return its value
function SweepRules.heatAt(H: any, h: Heat, now: number): number
	local dt = now - h.t
	if dt > 0 then
		h.v = SweepRules.heatStep(H, h.v, dt, h.on, now - h.offAt)
		h.t = now
	end
	return h.v
end

-- Turn the beam on or off at `now` (the meter is brought up to date first)
function SweepRules.setOn(H: any, h: Heat, on: boolean, now: number)
	SweepRules.heatAt(H, h, now)
	if h.on and not on then
		h.offAt = now
	end
	h.on = on
end

function SweepRules.overheated(H: any, v: number): boolean
	return v >= H.max - 1e-6
end

-- May a new beam start now? Not while locked out, and not with the meter past `start`
function SweepRules.canStart(H: any, h: Heat, now: number): boolean
	if now < h.lockUntil then
		return false
	end
	return SweepRules.heatAt(H, h, now) < H.start
end

-- The meter hit the top: lock it out `lockout` s (the meter keeps cooling from the top)
function SweepRules.overheat(H: any, h: Heat, now: number)
	SweepRules.setOn(H, h, false, now)
	h.v = H.max
	h.offAt = now - H.coolDelay -- it starts cooling at once, so the lockout shows the meter falling
	h.lockUntil = now + H.lockout
end

-- 0..1 for the HUD, and whether it is locked out now
function SweepRules.meter(H: any, h: Heat, now: number): (number, boolean)
	return SweepRules.heatAt(H, h, now) / H.max, now < h.lockUntil
end

-- Seconds a beam started at heat v may stay on before it overheats
function SweepRules.timeLeft(H: any, v: number): number
	return math.max(0, (H.max - v) / H.rise)
end

local function unit(x: number, y: number, z: number): (number, number, number)
	local m = math.sqrt(x * x + y * y + z * z)
	if m < 1e-6 then
		return 0, 0, -1
	end
	return x / m, y / m, z / m
end
SweepRules.unit = unit

-- Swing direction (px, py, pz) toward (wx, wy, wz) by at most maxDeg degrees (both unit-ised); returns a unit vector
function SweepRules.turn(
	px: number,
	py: number,
	pz: number,
	wx: number,
	wy: number,
	wz: number,
	maxDeg: number
): (number, number, number)
	px, py, pz = unit(px, py, pz)
	wx, wy, wz = unit(wx, wy, wz)
	local dot = math.clamp(px * wx + py * wy + pz * wz, -1, 1)
	local ang = math.acos(dot)
	local max = math.rad(math.max(0, maxDeg))
	if ang <= max or ang < 1e-6 then
		return wx, wy, wz
	end
	-- slerp by t = max / ang (a straight-back aim turns about any side: nudge the target a little)
	if ang > math.pi - 1e-3 then
		wx, wy, wz = unit(wx + 0.01, wy, wz - 0.01)
		dot = math.clamp(px * wx + py * wy + pz * wz, -1, 1)
		ang = math.acos(dot)
	end
	local t = max / ang
	local s = math.sin(ang)
	local a, b = math.sin((1 - t) * ang) / s, math.sin(t * ang) / s
	return unit(px * a + wx * b, py * a + wy * b, pz * a + wz * b)
end

-- A token bucket refilled at perSecond (at most perSecond held): true and one spent when there is one
function SweepRules.budget(b: Bucket, now: number, perSecond: number): boolean
	local dt = math.max(0, now - b.t)
	b.n = math.min(perSecond, b.n + dt * perSecond)
	b.t = now
	if b.n >= 1 then
		b.n -= 1
		return true
	end
	return false
end

function SweepRules.newBucket(now: number, perSecond: number): Bucket
	return { t = now, n = perSecond }
end

-- Room for one more live piece: under the hero's own cap and the server's
function SweepRules.room(mine: number, all: number, perHero: number, max: number): boolean
	return mine < perHero and all < max
end

-- No live spot within `gap` (flat) of (x, z)? spots: { { x = , z = } }
function SweepRules.spotFree(spots: { any }, x: number, z: number, gap: number): boolean
	local g2 = gap * gap
	for _, s in spots do
		local dx, dz = s.x - x, s.z - z
		if dx * dx + dz * dz < g2 then
			return false
		end
	end
	return true
end

-- Rime Breath: a robot in the breath this tick builds chill by dt; at freezeAt it freezes (returns the new chill
-- and true once, the moment it reaches it; the chill then resets so it must build again after the freeze)
function SweepRules.chill(
	book: { [number]: number },
	id: number,
	dt: number,
	freezeAt: number
): (number, boolean)
	local v = (book[id] or 0) + dt
	if v >= freezeAt - 1e-6 then
		book[id] = nil
		return freezeAt, true
	end
	book[id] = v
	return v, false
end

-- Out of the breath this tick: every robot not in `seen` loses fade x dt of its chill (gone at 0)
function SweepRules.fade(book: { [number]: number }, seen: { [number]: boolean }, dt: number, fade: number)
	for id, v in book do
		if not seen[id] then
			local left = v - dt * fade
			book[id] = if left > 1e-6 then left else nil
		end
	end
end

-- Does this hit shatter a frozen robot? A hard hit (a cast's coeff of at least shatterMin; never a tick of a held
-- beam, field or channel) on a robot frozen until frozenUntil
function SweepRules.shatters(
	frozenUntil: number?,
	now: number,
	coeff: number,
	shatterMin: number,
	tick: boolean
): boolean
	return frozenUntil ~= nil and now < frozenUntil and not tick and coeff >= shatterMin
end

-- The shatter's bonus damage for a hit that dealt `dealt`
function SweepRules.shatterBonus(dealt: number, shatter: number?): number
	return math.max(0, dealt * (shatter or 0))
end

-- The mouth: `drop` under the eye point (ex, ey, ez), x the body's scale (clamped like the eyes)
function SweepRules.mouth(
	ex: number,
	ey: number,
	ez: number,
	drop: number,
	scale: number?,
	maxScale: number?
): (number, number, number)
	local s = math.clamp(scale or 1, 0.2, maxScale or 4)
	return ex, ey - drop * s, ez
end

-- The Terrain region (min and max corners, on the 4-stud voxel grid) for a frozen sheet `size` across and `depth`
-- deep with its top at the water's surface y
function SweepRules.sheetRegion(
	x: number,
	y: number,
	z: number,
	size: number,
	depth: number
): (number, number, number, number, number, number)
	local h = size / 2
	local function lo(v: number): number
		return math.floor(v / 4) * 4
	end
	local function hi(v: number): number
		return math.ceil(v / 4) * 4
	end
	return lo(x - h), lo(y - depth), lo(z - h), hi(x + h), hi(y + 1), hi(z + h)
end

return SweepRules
