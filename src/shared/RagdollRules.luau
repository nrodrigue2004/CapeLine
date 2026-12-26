--!strict
-- Ragdoll: loose limbs without physics joints (nate, 2026-12-24: robots and people knocked into a ragdoll, players only
-- when they are beaten). Pure; numbers in Config.Brawl.ragdoll.
-- * throw(R, dir, share): the velocity the last hit gives a beaten hero ("the final hit decides how they fly")
-- * the code ragdoll: each R15 joint is a damped spring pushed about by how the body is thrown and turned, so a flying or
--   tumbling body's arms, legs and head trail and flop, the same shape of motion on every rig (NpcRig's robots, a hero's
--   own joints on a phone) with nothing detached: it can never come apart, stick in a wall or fail to reset.

local Ragdoll = {}

-- how far each joint may flop, radians either way of rest: { x, z }, and its share of the push
Ragdoll.JOINTS = {
	Neck = { 0.7, 0.5, 0.8 },
	Waist = { 0.5, 0.35, 0.5 },
	LeftShoulder = { 2.4, 1.3, 1.25 },
	RightShoulder = { 2.4, 1.3, 1.25 },
	LeftElbow = { 1.5, 0.1, 1.1 },
	RightElbow = { 1.5, 0.1, 1.1 },
	LeftWrist = { 0.6, 0.4, 0.9 },
	RightWrist = { 0.6, 0.4, 0.9 },
	LeftHip = { 1.4, 0.7, 1.0 },
	RightHip = { 1.4, 0.7, 1.0 },
	LeftKnee = { 1.6, 0.05, 1.05 },
	RightKnee = { 1.6, 0.05, 1.05 },
	LeftAnkle = { 0.5, 0.2, 0.7 },
	RightAnkle = { 0.5, 0.2, 0.7 },
} :: { [string]: { number } }
-- elbows only bend one way, knees the other
local ONE_WAY = { LeftElbow = 1, RightElbow = 1, LeftKnee = -1, RightKnee = -1 } :: { [string]: number }

export type State = { [string]: { number } } -- joint -> { x, z, vx, vz }

function Ragdoll.new(): State
	local s = {}
	for name in Ragdoll.JOINTS do
		s[name] = { 0, 0, 0, 0 }
	end
	return s
end

-- One step. ax, az: the body's push in its own frame (studs/s^2, x to its right, z to its back); ay: up; spin: its
-- turn rate about x and z (rad/s); lying: at rest on the ground (the limbs settle out flat). Bounded for any dt
function Ragdoll.step(
	R: any,
	s: State,
	dt: number,
	ax: number,
	ay: number,
	az: number,
	spinX: number,
	spinZ: number,
	lying: boolean?
)
	dt = math.clamp(dt, 0, 0.1)
	local n = math.max(1, math.ceil(dt / 0.02))
	local h = dt / n
	local function c(v: number): number
		return if v ~= v then 0 else math.clamp(v, -160, 160)
	end
	ax, ay, az, spinX, spinZ =
		c(ax), c(ay), c(az), math.clamp(c(spinX), -20, 20), math.clamp(c(spinZ), -20, 20)
	for name, J in Ragdoll.JOINTS do
		local v = s[name]
		if not v then
			v = { 0, 0, 0, 0 }
			s[name] = v
		end
		local side = if string.sub(name, 1, 4) == "Left"
			then -1
			elseif string.sub(name, 1, 5) == "Right" then 1
			else 0
		-- limbs trail behind the push, and fly out from the middle as the body spins
		local tx = (-az * 0.02 + ay * 0.012 - spinX * 0.09) * J[3]
		local tz = (-ax * 0.02 + side * (math.abs(spinX) + math.abs(spinZ)) * 0.07 - spinZ * 0.05) * J[3]
		if lying then
			tx, tz = side * 0.12 * J[3], side * 0.5 * J[3]
		end
		local way = ONE_WAY[name]
		if way then
			tx = way * math.abs(tx)
		end
		tx, tz = math.clamp(tx, -J[1], J[1]), math.clamp(tz, -J[2], J[2])
		for _ = 1, n do
			v[3] += ((tx - v[1]) * R.stiff - v[3] * R.damp) * h
			v[4] += ((tz - v[2]) * R.stiff - v[4] * R.damp) * h
			v[1] = math.clamp(v[1] + v[3] * h, -J[1], J[1])
			v[2] = math.clamp(v[2] + v[4] * h, -J[2], J[2])
			if way and v[1] * way < 0 then
				v[1], v[3] = 0, 0
			end
		end
	end
end

-- The velocity a beaten hero is thrown at. dx, dz: from what hit them (flat); share: the last hit over their max health;
-- boss: a boss did it
function Ragdoll.throw(
	H: any,
	dx: number,
	dz: number,
	share: number,
	boss: boolean?
): (number, number, number)
	local l = math.sqrt(dx * dx + dz * dz)
	if l < 1e-3 then
		dx, dz, l = 0, 1, 1
	end
	local k = math.clamp(share / H.fullShare, 0, 1)
	local speed = if boss then H.boss else H.throw[1] + (H.throw[2] - H.throw[1]) * k
	return dx / l * speed, speed * H.up, dz / l * speed
end

return Ragdoll
