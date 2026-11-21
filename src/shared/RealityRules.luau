--!strict
-- RealityRules: the Reality path's rules as plain maths (Mystic, 2026-11-21; nate: "For mystic we can go dark, time,
-- space, reality, soul."), so Lune tests what the server (CombatService, CastPlan, EnemySim) and the devices
-- (Fx.RealityFx, MoveController) do.
-- * Unreal Step's way: a phase dash goes through buildings but never down into the street (a downward aim is
--   flattened), the same on the server's plan and the hero's own device.
-- * toys (Rubber Reality, Page Tear): a robot redrawn as a toy does nothing but wobble (EnemySim); a player is only
--   slowed (pvpKind), and devices draw at most `cap` toys at once (the rest stay robots on screen, still harmless).
-- * Sketch Drop's conjured thing: a car, now and then a boulder, a city bus at a full charge.
-- * the analytics bucket for how many robots one cast turned.

local RealityRules = {}

-- The way a phase dash goes: the aim, with any downward part taken out (never into the street or the ground).
-- Returns a unit vector (straight ahead when the aim was straight down).
function RealityRules.phaseDir(dx: number, dy: number, dz: number): (number, number, number)
	if dy < 0 then
		dy = 0
	end
	local m = math.sqrt(dx * dx + dy * dy + dz * dz)
	if m < 1e-4 then
		return 0, 0, -1
	end
	return dx / m, dy / m, dz / m
end

-- The status a flagged player gets in place of a row's: a row's own pvpKind first (Flip Panel's float), then a toy
-- or a fear is only a slow; anything else as it is
function RealityRules.pvpKind(eff: any, kind: string): string
	if eff and eff.pvpKind then
		return eff.pvpKind
	end
	if kind == "toy" then
		return "slow"
	end
	return kind
end

-- What Sketch Drop draws: a city bus at a full charge, else a boulder every third cast, else a car
function RealityRules.conjurePick(seq: number, chargeLevel: number?): string
	if (chargeLevel or 0) >= 0.99 then
		return "bus"
	end
	if seq % 3 == 0 then
		return "boulder"
	end
	return "car"
end

-- The toy a row's robots are drawn as on devices ("duck" unless the row says)
function RealityRules.toyLook(row: any): string
	return (row and row.toyLook) or "duck"
end

export type Toy = { untilT: number, look: string }

-- A device's live toys (id -> toy): a robot already a toy keeps the longer time; a new one is drawn only while
-- fewer than `cap` are live. Returns true when the robot is (still) drawn as a toy.
function RealityRules.keepToy(
	book: { [number]: Toy },
	id: number,
	untilT: number,
	look: string,
	cap: number
): boolean
	local t = book[id]
	if t then
		if untilT > t.untilT then
			t.untilT = untilT
		end
		return true
	end
	local n = 0
	for _ in book do
		n += 1
	end
	if n >= cap then
		return false
	end
	book[id] = { untilT = untilT, look = look }
	return true
end

-- Drop the toys whose time is up; returns their ids (the device turns them back into robots)
function RealityRules.sweep(book: { [number]: Toy }, now: number): { number }
	local out = {}
	for id, t in book do
		if t.untilT <= now then
			table.insert(out, id)
		end
	end
	for _, id in out do
		book[id] = nil
	end
	return out
end

-- How many robots one cast turned, as an analytics bucket
function RealityRules.turnedBucket(n: number): string
	if n <= 0 then
		return "none"
	elseif n <= 3 then
		return "few"
	end
	return "many"
end

return RealityRules
