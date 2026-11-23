--!strict
-- EyeBeams: the eye beam style pick (nate 2026-11-21 03:04Z: "Yes we should have eye beams for sure"; Everything
-- Left 769). A hero picks where its beam and ray powers fire from: the hands (0, the default) or the eyes (1). Saved
-- per character (beamFrom), set on the POWERS screen (HeroBeamFrom). Purely a look: the same damage, range,
-- cooldown and cost; only the start point moves, and the server's hit query starts from the same point with the
-- same lag rewind (CombatService). Config.Combat.eyeBeam lists the rows and the eye geometry.
-- Pure: no Roblox types, so Lune tests it.

local EyeBeams = {}

EyeBeams.HANDS = 0
EyeBeams.EYES = 1

local CHEST_UP = 1.5 -- CombatService's and CombatClient's chest point (hands)

local function E(config: any): any
	return config.Combat.eyeBeam
end

-- Is this row a beam or ray power that may fire from the eyes? Weapon moves never do (they fire from the weapon)
function EyeBeams.eligible(config: any, row: any?): boolean
	if not row or row.weapon or row.set == "Weapon" then
		return false
	end
	return E(config).abilities[row.id or ""] == true
end

-- A saved or sent choice, cleaned: 0 hands, 1 eyes
function EyeBeams.clean(v: any): number
	return if v == EyeBeams.EYES then EyeBeams.EYES else EyeBeams.HANDS
end

-- Does a hero with this choice fire this row from its eyes?
-- (a row with `eyes`, Searing Gaze since 2026-11-23, is an eye power: it always fires from the eyes)
function EyeBeams.uses(config: any, beamFrom: number?, row: any?): boolean
	if row and row.eyes == true and not row.weapon and row.set ~= "Weapon" then
		return true
	end
	return beamFrom == EyeBeams.EYES and EyeBeams.eligible(config, row)
end

local function flat(dx: number, dz: number): (number, number)
	local m = math.sqrt(dx * dx + dz * dz)
	if m < 1e-4 then
		return 0, -1
	end
	return dx / m, dz / m
end

-- Where a cast starts from the root's centre (rx, ry, rz) along aim (dx, dy, dz): the chest for hands; for eyes
-- the eye point, `up` above the root and `forward` along the flat aim, both x the body's scale (clamped)
function EyeBeams.origin(
	config: any,
	eyes: boolean,
	rx: number,
	ry: number,
	rz: number,
	dx: number,
	dz: number,
	scale: number?
): (number, number, number)
	if not eyes then
		return rx, ry + CHEST_UP, rz
	end
	local e = E(config)
	local s = math.clamp(scale or 1, 0.2, e.maxScale)
	local fx, fz = flat(dx, dz)
	return rx + fx * e.forward * s, ry + e.up * s, rz + fz * e.forward * s
end

-- The two eyes either side of the eye centre (cx, cy, cz) facing flat (dx, dz): left then right
function EyeBeams.eyes(
	config: any,
	cx: number,
	cy: number,
	cz: number,
	dx: number,
	dz: number,
	scale: number?
): ({ number }, { number })
	local e = E(config)
	local s = scale or 1
	local fx, fz = flat(dx, dz)
	-- right of facing (fx, fz) is (-fz, fx) in Roblox's axes (x right, z back): facing -z, right is +x
	local rxv, rzv = -fz, fx
	local a = e.apart * s
	return { cx - rxv * a, cy, cz - rzv * a }, { cx + rxv * a, cy, cz + rzv * a }
end

-- Where the twin beams meet: `merge` studs out along the aim, at most half of the beam's length
function EyeBeams.merge(
	config: any,
	cx: number,
	cy: number,
	cz: number,
	dx: number,
	dy: number,
	dz: number,
	length: number
): (number, number, number)
	local m = math.sqrt(dx * dx + dy * dy + dz * dz)
	if m < 1e-4 then
		return cx, cy, cz
	end
	local d = math.min(E(config).merge, math.max(0, length) * 0.5)
	return cx + dx / m * d, cy + dy / m * d, cz + dz / m * d
end

-- The pose clip for an eye cast: "eyeChannel" for a held beam, "eyeWindup" for a wind-up, else "eyeCast"
function EyeBeams.clip(row: any, windup: boolean?): string
	if windup then
		return "eyeWindup"
	end
	if row and (row.channel or row.sweep) then
		return "eyeChannel"
	end
	return "eyeCast"
end

-- The eye glow's distance in front of the head's centre: the head's front face, or a mask or helmet's front when
-- it sits further out (fronts: each head piece's front distance), capped so a big hat never pushes it far
function EyeBeams.glowFront(headDepth: number, fronts: { number }): number
	local f = headDepth * 0.5 + 0.04
	for _, v in fronts do
		if v > f and v < headDepth * 0.5 + 1.2 then
			f = v + 0.04
		end
	end
	return f
end

return EyeBeams
