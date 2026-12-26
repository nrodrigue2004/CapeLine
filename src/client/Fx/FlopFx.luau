-- FlopFx: loose limbs on this device (nate's overhaul doc 3E, 2026-12-25; Shared.Ragdoll, Config.Brawl.ragdoll). A body
-- thrown through the air or tumbling flops its arms, legs and head behind it. It is a code ragdoll on the rig's own joints:
-- no joint is ever taken off, so nothing can fall apart, jam in a wall or fail to come back. Only so many bodies flop at
-- once by the preset (Config.Presets <preset>.ragdolls, the nearest to the camera); the rest keep their plain tumble.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Ragdoll = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RagdollRules"))
local QualityController = require(script.Parent.Parent.Controllers.QualityController)

local FlopFx = {}

local R = Config.Brawl.ragdoll.robot

export type Flop = { s: Ragdoll.State, at: Vector3?, vel: Vector3, rot: CFrame?, seen: number }

local used = 0
local usedLast = 0
local far = math.huge -- the farthest that got a turn last frame: when full, nearer ones go first
local farNow = 0

-- once a frame, before the bodies are posed
function FlopFx.frame()
	usedLast = used
	far = if used >= (QualityController.preset.ragdolls or 8) then farNow else math.huge
	used, farNow = 0, 0
end

-- May this body flop this frame? dist: studs to the camera
function FlopFx.allow(dist: number): boolean
	local cap = QualityController.preset.ragdolls or 8
	if used >= cap or dist > far + 25 then
		return false
	end
	used += 1
	farNow = math.max(farNow, dist)
	return true
end

function FlopFx.count(): number
	return usedLast
end

function FlopFx.new(): Flop
	return { s = Ragdoll.new(), at = nil, vel = Vector3.zero, rot = nil, seen = 0 }
end

-- One frame for a body now at root (its pose in the world)
function FlopFx.step(f: Flop, root: CFrame, dt: number, lying: boolean?)
	if dt <= 1e-4 then
		return
	end
	local now = os.clock()
	if now - f.seen > 0.3 then
		f.at, f.rot, f.vel = nil, nil, Vector3.zero -- it was not flopping a moment ago: start from here
	end
	f.seen = now
	local v = if f.at then (root.Position - f.at) / dt else Vector3.zero
	if v.Magnitude > 400 then
		v = Vector3.zero -- moved by the server, not thrown
	end
	local accel = (v - f.vel) / dt
	f.vel = f.vel:Lerp(v, math.min(1, dt * 20))
	-- the air drags the limbs back along the flight; a stop throws them on
	local push = root:VectorToObjectSpace(v * 1.6 + accel * 0.15)
	local sx, sz = 0, 0
	if f.rot then
		local rx, _, rz = (f.rot:Inverse() * root.Rotation):ToOrientation()
		sx, sz = rx / dt, rz / dt
	end
	f.at, f.rot = root.Position, root.Rotation
	Ragdoll.step(R, f.s, dt, push.X, push.Y, push.Z, sx, sz, lying)
end

-- Its joints through put(joint, turn)
function FlopFx.write(f: Flop, put: (string, CFrame) -> ())
	for joint, v in f.s do
		put(joint, CFrame.Angles(v[1], 0, v[2]))
	end
end

return FlopFx
