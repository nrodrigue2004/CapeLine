--!strict
-- AnimIK: two-handed holds for the hand-keyed clips (pt-anims, nate's playtest 2026-11-19: "Some of them might
-- need two handed animations"). A two-handed weapon's moves were keyed arm by arm, so the off hand only roughly
-- followed the hilt. pin() rewrites a clip's left arm so the left hand sits on the weapon at every key of the
-- right arm: forward kinematics finds the right hand's grip and the weapon's line in the upper torso's frame
-- (both shoulders hang off the UpperTorso, so the waist, root and legs never matter), the left hand's spot is
-- a set gap along that line (behind the right hand on a hilt, in front of it on a shaft or a barrel), and a
-- two-bone solve (elbow down, out and back) gives the left shoulder and elbow angles. It runs once when
-- HeroAnim loads (data in, data out); nothing is solved per frame.
-- Joint maths as HeroAnimator writes it: a child part = parent * C0 * CFrame.Angles(rx, ry, rz) * C1:Inverse(),
-- with the rig's axis-aligned attachments as C0 and C1. Angles in degrees.
-- Pure: no Roblox types, so Lune tests it.

local AnimIK = {}

type V = { number }
type M = { { number } }
type Key = { number } -- { t, rx, ry, rz, py, linear? }
type Clip = { dur: number, loop: boolean?, joints: { [string]: { Key } } }

local function mul(a: M, b: M): M
	local o = {}
	for i = 1, 3 do
		o[i] = {}
		for j = 1, 3 do
			o[i][j] = a[i][1] * b[1][j] + a[i][2] * b[2][j] + a[i][3] * b[3][j]
		end
	end
	return o
end
local function ap(m: M, v: V): V
	return {
		m[1][1] * v[1] + m[1][2] * v[2] + m[1][3] * v[3],
		m[2][1] * v[1] + m[2][2] * v[2] + m[2][3] * v[3],
		m[3][1] * v[1] + m[3][2] * v[2] + m[3][3] * v[3],
	}
end
local function add(a: V, b: V): V
	return { a[1] + b[1], a[2] + b[2], a[3] + b[3] }
end
local function sub(a: V, b: V): V
	return { a[1] - b[1], a[2] - b[2], a[3] - b[3] }
end
local function scl(a: V, s: number): V
	return { a[1] * s, a[2] * s, a[3] * s }
end
local function dot(a: V, b: V): number
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end
local function cross(a: V, b: V): V
	return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end
local function len(a: V): number
	return math.sqrt(dot(a, a))
end
local function unit(a: V): V
	local l = len(a)
	return if l > 1e-9 then scl(a, 1 / l) else { 0, -1, 0 }
end
AnimIK.len = len
local function transpose(m: M): M
	return { { m[1][1], m[2][1], m[3][1] }, { m[1][2], m[2][2], m[3][2] }, { m[1][3], m[2][3], m[3][3] } }
end
AnimIK.sub = sub

-- CFrame.Angles(rx, ry, rz) in degrees: Rx * Ry * Rz
function AnimIK.angles(a: { number }?): M
	local rx, ry, rz = math.rad(a and a[1] or 0), math.rad(a and a[2] or 0), math.rad(a and a[3] or 0)
	local cx, sx, cy, sy, cz, sz =
		math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
	local X = { { 1, 0, 0 }, { 0, cx, -sx }, { 0, sx, cx } }
	local Y = { { cy, 0, sy }, { 0, 1, 0 }, { -sy, 0, cy } }
	local Z = { { cz, -sz, 0 }, { sz, cz, 0 }, { 0, 0, 1 } }
	return mul(mul(X, Y), Z)
end

-- a rotation's XYZ angles (degrees), the inverse of angles()
local function euler(R: M): V
	local sy = math.clamp(R[1][3], -1, 1)
	local y = math.asin(sy)
	local x, z
	if math.abs(sy) < 0.9999 then
		x = math.atan2(-R[2][3], R[3][3])
		z = math.atan2(-R[1][2], R[1][1])
	else
		x = math.atan2(R[3][2], R[2][2])
		z = 0
	end
	return { math.deg(x), math.deg(y), math.deg(z) }
end

-- The arm's rig numbers from a Config.HeroRig-shaped table: attachments by part
export type Arm = {
	shoulder: { L: V, R: V }, -- the shoulder joints on the UpperTorso
	upper: { L: { V }, R: { V } }, -- the upper arm's shoulder and elbow attachments
	lower: { L: { V }, R: { V } }, -- the lower arm's elbow and wrist attachments
	hand: { L: { V }, R: { V } }, -- the hand's wrist and grip attachments
}
function AnimIK.arm(rig: any): Arm
	local P = rig.parts
	local function at(part: string, name: string): V
		local v = P[part].attachments[name]
		assert(v, "AnimIK: missing " .. part .. "." .. name)
		return { v[1], v[2], v[3] }
	end
	local out: any = { shoulder = {}, upper = {}, lower = {}, hand = {} }
	for _, s in { "Left", "Right" } do
		local k = string.sub(s, 1, 1)
		out.shoulder[k] = at("UpperTorso", s .. "ShoulderRigAttachment")
		out.upper[k] = {
			at(s .. "UpperArm", s .. "ShoulderRigAttachment"),
			at(s .. "UpperArm", s .. "ElbowRigAttachment"),
		}
		out.lower[k] =
			{ at(s .. "LowerArm", s .. "ElbowRigAttachment"), at(s .. "LowerArm", s .. "WristRigAttachment") }
		out.hand[k] = { at(s .. "Hand", s .. "WristRigAttachment"), at(s .. "Hand", s .. "GripAttachment") }
	end
	return out :: Arm
end

-- One hand's grip point and the hand's rotation in the UpperTorso's frame, from shoulder, elbow and wrist angles
function AnimIK.hand(arm: Arm, side: string, sh: V?, el: V?, wr: V?): (V, M)
	local R1 = AnimIK.angles(sh)
	local cU = sub(arm.shoulder[side], ap(R1, arm.upper[side][1]))
	local R2 = mul(R1, AnimIK.angles(el))
	local cL = sub(add(cU, ap(R1, arm.upper[side][2])), ap(R2, arm.lower[side][1]))
	local R3 = mul(R2, AnimIK.angles(wr))
	local cH = sub(add(cL, ap(R2, arm.lower[side][2])), ap(R3, arm.hand[side][1]))
	return add(cH, ap(R3, arm.hand[side][2])), R3
end

-- a rotation's unit quaternion (w, x, y, z)
local function quatOf(W: M): (number, number, number, number)
	local tr = W[1][1] + W[2][2] + W[3][3]
	if tr > 0 then
		local k = math.sqrt(tr + 1) * 2
		return k / 4, (W[3][2] - W[2][3]) / k, (W[1][3] - W[3][1]) / k, (W[2][1] - W[1][2]) / k
	elseif W[1][1] > W[2][2] and W[1][1] > W[3][3] then
		local k = math.sqrt(1 + W[1][1] - W[2][2] - W[3][3]) * 2
		return (W[3][2] - W[2][3]) / k, k / 4, (W[1][2] + W[2][1]) / k, (W[1][3] + W[3][1]) / k
	elseif W[2][2] > W[3][3] then
		local k = math.sqrt(1 + W[2][2] - W[1][1] - W[3][3]) * 2
		return (W[1][3] - W[3][1]) / k, (W[1][2] + W[2][1]) / k, k / 4, (W[2][3] + W[3][2]) / k
	end
	local k = math.sqrt(1 + W[3][3] - W[1][1] - W[2][2]) * 2
	return (W[2][1] - W[1][2]) / k, (W[1][3] + W[3][1]) / k, (W[2][3] + W[3][2]) / k, k / 4
end
-- the rotation of `deg` degrees about the unit axis k
local function axisAngle(k: V, deg: number): M
	local a = math.rad(deg)
	local ca, sa = math.cos(a), math.sin(a)
	local x, y, z = k[1], k[2], k[3]
	return {
		{ ca + x * x * (1 - ca), x * y * (1 - ca) - z * sa, x * z * (1 - ca) + y * sa },
		{ y * x * (1 - ca) + z * sa, ca + y * y * (1 - ca), y * z * (1 - ca) - x * sa },
		{ z * x * (1 - ca) - y * sa, z * y * (1 - ca) + x * sa, ca + z * z * (1 - ca) },
	}
end
-- how far a rotation turns (degrees)
function AnimIK.turn(R: M): number
	return math.deg(math.acos(math.clamp((R[1][1] + R[2][2] + R[3][3] - 1) / 2, -1, 1)))
end
-- the same turn, at most `most` degrees (about its own axis). Near a half turn the axis can be read either way;
-- prev (the last frame's result) picks the reading nearer it, so a held-back turn never flips over
function AnimIK.clampTurn(R: M, most: number, prev: M?): M
	local deg = AnimIK.turn(R)
	if deg <= most then
		return R
	end
	local w, x, y, z = quatOf(R)
	local k = unit({ x, y, z })
	if w < 0 then
		k = scl(k, -1)
	end
	local a = axisAngle(k, most)
	if prev and deg > 150 then
		local b = axisAngle(scl(k, -1), most)
		if AnimIK.turn(mul(transpose(prev), b)) < AnimIK.turn(mul(transpose(prev), a)) then
			return b
		end
	end
	return a
end

-- One arm's shoulder and elbow angles that put its grip on `target` (UpperTorso frame); the elbow points
-- down, out and back. An out-of-reach target is reached for along the same line. The shoulder joint sits at
-- the upper arm's inner top corner (v1, shoulder to elbow, is not straight down), so the bend comes from the
-- distance and the shoulder from mapping the arm's own frame (reach line, elbow side) onto the wanted one.
local ROLL_COST = 0.15 -- AnimIK.solve's steady roll: degrees of turn that one degree off the pole is worth
local POLE = { L = unit({ -0.55, -1, 0.45 }), R = unit({ 0.55, -1, 0.45 }) }
local MAX_BEND = 150
local function frame(a: V, b: V): M -- columns: a, b made perpendicular to a, and a x b
	local x = unit(a)
	local y = sub(b, scl(x, dot(b, x)))
	if len(y) < 1e-6 then
		y = if math.abs(x[2]) < 0.9 then { 0, 1, 0 } else { 1, 0, 0 }
		y = sub(y, scl(x, dot(y, x)))
	end
	y = unit(y)
	local z = cross(x, y)
	return { { x[1], y[1], z[1] }, { x[2], y[2], z[2] }, { x[3], y[3], z[3] } }
end
local function segs(arm: Arm, side: string, toWrist: boolean?): (V, number)
	local v1 = sub(arm.upper[side][2], arm.upper[side][1]) -- shoulder joint to elbow, in the upper arm's frame
	local b = len(sub(arm.lower[side][2], arm.lower[side][1]))
	if not toWrist then
		b += len(sub(arm.hand[side][2], arm.hand[side][1]))
	end
	return v1, b
end
local function reachOf(v1: V, b: number, e: number): V -- shoulder joint to grip with the elbow bent e degrees
	local r = math.rad(e)
	return add(v1, { 0, -b * math.cos(r), -b * math.sin(r) })
end
-- the furthest an arm's grip reaches from its shoulder joint
function AnimIK.reach(arm: Arm, side: string): number
	local v1, b = segs(arm, side)
	return len(reachOf(v1, b, 0))
end
-- returns the shoulder and elbow angles and the forearm's rotation (for the wrist). toWrist: the target is
-- the wrist joint, not the grip (the hand then turns on its own)
-- pole: where the elbow should point (default down, out and back)
function AnimIK.solve(arm: Arm, side: string, target: V, toWrist: boolean?, pole: V?, prev: M?): (V, V, M, M)
	local S = arm.shoulder[side]
	local v1, b = segs(arm, side, toWrist)
	local d = sub(target, S)
	local L = len(d)
	-- the bend that gives this reach (|reach(e)| falls as e grows), by bisection: cheap and always defined
	local lo, hi = 0, MAX_BEND
	if L >= len(reachOf(v1, b, 0)) then
		hi = 0
	elseif L <= len(reachOf(v1, b, MAX_BEND)) then
		lo = MAX_BEND
	else
		for _ = 1, 30 do
			local mid = (lo + hi) * 0.5
			if len(reachOf(v1, b, mid)) > L then
				lo = mid
			else
				hi = mid
			end
		end
	end
	local e = (lo + hi) * 0.5
	-- map the arm's (reach line, elbow side) frame onto (the target line, the pole side)
	local R = mul(frame(d, pole or POLE[side]), transpose(frame(reachOf(v1, b, e), v1)))
	if prev and len(d) > 1e-6 then
		-- steady (the twisted arms, 2026-11-21): the whole arm may roll about the shoulder-to-target line without
		-- moving the hand; take the roll nearest the last frame's arm (a little cost for leaving the pole), so a
		-- fast swing never flips the elbow over between two frames
		local ax = unit(d)
		-- the roll th that brings A(th) R nearest prev maximises trace(A(th) Q), Q = R prev^T, which is
		-- k.Qk + cos th (tr Q - k.Qk) + sin th (the axial part of Q): th* = atan2 of those two
		local Q = mul(R, transpose(prev))
		local kx, ky, kz = ax[1], ax[2], ax[3]
		local kQk = dot(ax, ap(Q, ax))
		local A = Q[1][1] + Q[2][2] + Q[3][3] - kQk
		local B = kx * (Q[2][3] - Q[3][2]) + ky * (Q[3][1] - Q[1][3]) + kz * (Q[1][2] - Q[2][1])
		local star = math.deg(math.atan2(B, A))
		local pT = transpose(prev)
		local best, bestCost = R, AnimIK.turn(mul(pT, R))
		for _, f in { 1, 0.75, 0.5, 0.25 } do
			local deg = star * f
			local Rk = mul(axisAngle(ax, deg), R)
			local c = AnimIK.turn(mul(pT, Rk)) + math.abs(deg) * ROLL_COST
			if c < bestCost then
				best, bestCost = Rk, c
			end
		end
		R = best
	end
	return euler(R), { e, 0, 0 }, mul(R, AnimIK.angles({ e, 0, 0 })), R
end
-- The forearm's roll (AnimIK.pin): a wrist turn W (the forearm's frame) split into a twist about the forearm's
-- own line, which goes into the elbow (its y channel: the elbow's bend is x, then the roll), and the bend that is
-- left for the wrist. The twist is held to +-TWIST degrees (what is over stays in the wrist). elbow: the solved
-- elbow angles ({ bend, 0, 0 }). Returns the elbow's and the wrist's new angles.
local TWIST = 90
AnimIK.TWIST = TWIST
local BEND = 95 -- the wrist's bend at most, degrees (AnimIK.pin)
local SPLIT = 30 -- AnimIK.pin: an arm joint turning more than this between two keys gets keys between
AnimIK.BEND = BEND
function AnimIK.split(arm: Arm, side: string, elbow: V, W: M, prevTwist: number?): (V, V, number)
	local f = unit(sub(arm.lower[side][2], arm.lower[side][1])) -- elbow to wrist, straight down the forearm (-Y)
	-- swing-twist: W's quaternion (w, v); its twist about f is (w, (v . f) f), the same whichever goes first
	local qw, qx, qy, qz = quatOf(W)
	local along = qx * f[1] + qy * f[2] + qz * f[3]
	local th = 2 * math.deg(math.atan2(along, qw)) -- the twist about f, degrees
	th = (th + 180) % 360 - 180
	-- the turn nearest the last frame's (a twist through 180 degrees carries on instead of flipping sides)
	if prevTwist then
		while th - prevTwist > 180 do
			th -= 360
		end
		while th - prevTwist < -180 do
			th += 360
		end
	end
	local raw = th
	th = math.clamp(th, -TWIST, TWIST)
	-- f is -y: a turn of th about f is a turn of -th about y, which the elbow takes after its bend (x then y)
	local yRoll = if f[2] < 0 then -th else th
	local T = AnimIK.angles({ 0, yRoll, 0 })
	return { elbow[1], yRoll, 0 }, euler(mul(transpose(T), W)), raw
end

function AnimIK.solveLeft(arm: Arm, target: V): (V, V)
	local s, e = AnimIK.solve(arm, "L", target)
	return s, e
end

-- the left hand's spot for one pose of the right arm: `gap` studs along the weapon's line (aim: the weapon's
-- pointing direction in the right hand's frame) from the right grip
function AnimIK.target(arm: Arm, angs: { [string]: V }, aim: V, gap: number): V
	local grip, R3 = AnimIK.hand(arm, "R", angs.RightShoulder, angs.RightElbow, angs.RightWrist)
	return add(grip, scl(ap(R3, unit(aim)), gap))
end

-- keep an angle close to the one before it (no 350-degree swings between keys)
local function near(v: number, prev: number?): number
	if not prev then
		return v
	end
	while v - prev > 180 do
		v -= 360
	end
	while v - prev < -180 do
		v += 360
	end
	return v
end

-- A point within `r` of `c` (the closest one to p)
local function into(p: V, c: V, r: number): V
	local d = sub(p, c)
	local l = len(d)
	return if l <= r then p else add(c, scl(d, r / l))
end

-- A copy of `clip` that holds the weapon in both hands, re-keyed at every key time of the right arm. The
-- weapon keeps its line (the right hand's turn) and as much of its place as both arms can reach: the blocky
-- body's shoulders are wide and its arms short, so the grip is drawn in toward the chest until the left
-- hand's spot (gap studs along the weapon) is within the left arm's reach too; then both arms are solved
-- onto it and the wrists turn so both hands keep the weapon's line. sample(clip, t) gives the joint angles.
function AnimIK.pin(
	clip: Clip,
	arm: Arm,
	aim: V,
	gap: number,
	sample: (Clip, number) -> { [string]: V }
): Clip
	local times: { number } = {}
	local seen: { [number]: boolean } = {}
	for _, j in { "RightShoulder", "RightElbow", "RightWrist" } do
		for _, k in clip.joints[j] or {} do
			local t = math.floor(k[1] * 1000 + 0.5) / 1000
			if not seen[t] then
				seen[t] = true
				table.insert(times, t)
			end
		end
	end
	if #times == 0 then
		times = { 0 }
	end
	-- and every frame between (the arms' keys are linear between these, so the ease is the original clip's)
	local step = 1 / 30
	local n = math.max(1, math.floor(clip.dur / step + 0.5))
	for i = 0, n do
		local t = math.floor(clip.dur * i / n * 1000 + 0.5) / 1000
		if not seen[t] then
			seen[t] = true
			table.insert(times, t)
		end
	end
	if #clip.joints.RightShoulder == 1 and #(clip.joints.RightElbow or {}) <= 1 then
		times = { 0 } -- a held pose (a stance) stays one key
	end
	table.sort(times)
	local rL, rR = AnimIK.reach(arm, "L") * 0.96, AnimIK.reach(arm, "R") * 0.96
	local out: { [string]: { Key } } = {
		RightShoulder = {},
		RightElbow = {},
		RightWrist = {},
		LeftShoulder = {},
		LeftElbow = {},
		LeftWrist = {},
	}
	local prev: { [string]: V } = {}
	local function put(joint: string, t: number, a: V)
		local p = prev[joint]
		if p then
			-- the same turn has two XYZ angle sets: keep the one nearer the last key (no flip near 90 degrees)
			local x = { near(a[1], p[1]), near(a[2], p[2]), near(a[3], p[3]) }
			local y = { near(a[1] + 180, p[1]), near(180 - a[2], p[2]), near(a[3] + 180, p[3]) }
			local dx = math.abs(x[1] - p[1]) + math.abs(x[2] - p[2]) + math.abs(x[3] - p[3])
			local dy = math.abs(y[1] - p[1]) + math.abs(y[2] - p[2]) + math.abs(y[3] - p[3])
			a = if dy < dx then y else x
		end
		prev[joint] = a
		table.insert(out[joint], { t, a[1], a[2], a[3], 0, 1 }) -- the 6th: linear to the next key
	end
	-- the solve's carried state from key to key (the last arm rolls, the forearm twist, the left elbow's way)
	type State = { R: M?, L: M?, tw: number?, elbowL: V?, wrist: M? }
	local function solveAt(t: number, st: State): ({ [string]: V }, State)
		local nst: State = { R = st.R, L = st.L, tw = st.tw, elbowL = st.elbowL, wrist = st.wrist }
		local angs = sample(clip, t)
		local G, R3 = AnimIK.hand(arm, "R", angs.RightShoulder, angs.RightElbow, angs.RightWrist)
		local G0 = G
		-- the twisted arms (nate's playtest 2026-11-21: "Some of the two handed animations get wonky and his arms
		-- get twisted up"): the old solve made both wrists take the weapon's whole turn, so a wrist bent and spun
		-- up to 180 degrees. Now the right arm is solved with its elbow where the keyed elbow pointed and its roll
		-- kept near the last key's (AnimIK.solve's steady), the forearm takes the roll (AnimIK.split, at most
		-- TWIST) and the wrist bends at most BEND, so the weapon's line gives a little rather than the wrist
		-- breaking. The left hand then closes on its spot along the weapon as the right hand really holds it,
		-- with a straight wrist (a fist round a hilt turns freely about it).
		local sR = angs.RightShoulder or { 0, 0, 0 }
		local eR = angs.RightElbow or { 0, 0, 0 }
		local wRist = angs.RightWrist or { 0, 0, 0 }
		local RH = R3
		local solved = false
		for _ = 1, 6 do
			local off = scl(ap(RH, unit(aim)), gap)
			-- draw the grip in until both hands reach (alternate the two reach spheres; a few rounds settle it)
			for _ = 1, 8 do
				G = sub(into(add(G, off), arm.shoulder.L, rL), off)
				G = into(G, arm.shoulder.R, rR)
			end
			if len(sub(G, G0)) < 1e-4 and solved then
				break
			end
			solved = true
			local wR = sub(G, ap(R3, sub(arm.hand.R[2], arm.hand.R[1])))
			local keyed = ap(AnimIK.angles(angs.RightShoulder), sub(arm.upper.R[2], arm.upper.R[1]))
			local s1, e1, R2R, R1R =
				AnimIK.solve(arm, "R", wR, true, unit(add(POLE.R, scl(unit(keyed), 2))), nst.R)
			local e2, w2, raw = AnimIK.split(arm, "R", e1, mul(transpose(R2R), R3), nst.tw)
			nst.R, nst.tw = R1R, raw
			sR, eR = s1, e2
			local Wc = AnimIK.clampTurn(AnimIK.angles(w2), BEND, nst.wrist)
			nst.wrist = Wc
			wRist = euler(Wc)
			G, RH = AnimIK.hand(arm, "R", sR, eR, wRist)
			G0 = G
		end
		local off = scl(ap(RH, unit(aim)), gap)
		local spot = into(add(G, off), arm.shoulder.L, rL / 0.96)
		local pole = if nst.elbowL then unit(add(POLE.L, scl(unit(nst.elbowL), 2))) else POLE.L
		local sL, eL, _, R1L = AnimIK.solve(arm, "L", spot, false, pole, nst.L)
		nst.L = R1L
		nst.elbowL = ap(AnimIK.angles(sL), sub(arm.upper.L[2], arm.upper.L[1]))
		return {
			RightShoulder = sR,
			RightElbow = eR,
			RightWrist = wRist,
			LeftShoulder = sL,
			LeftElbow = eL,
			LeftWrist = { 0, 0, 0 },
		},
			nst
	end
	-- a key that turns an arm joint more than SPLIT degrees from the last gets keys between (up to 3 halvings),
	-- so the linear blend between keys never sweeps a hand off the weapon
	local state: State = {}
	local last: { [string]: V }? = nil
	local function emit(t: number, tp: number?, depth: number)
		local res, nst = solveAt(t, state)
		if last and tp and depth < 3 and t - tp > 0.004 then
			local most = 0
			for j, a in res do
				most = math.max(most, AnimIK.turn(mul(transpose(AnimIK.angles(last[j])), AnimIK.angles(a))))
			end
			if most > SPLIT then
				local mid = math.floor((t + tp) * 500 + 0.5) / 1000
				emit(mid, tp, depth + 1)
				emit(t, mid, depth + 1)
				return
			end
		end
		state, last = nst, res
		for _, j in { "RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow", "LeftWrist" } do
			put(j, t, res[j])
		end
	end
	local tp: number? = nil
	for _, t in times do
		emit(t, tp, 0)
		tp = t
	end
	local joints = table.clone(clip.joints)
	for j, keys in out do
		-- a loop ends where it starts (no pop); angles stay within a turn either way
		if clip.loop and #keys > 1 then
			local a = keys[1]
			keys[#keys] = { keys[#keys][1], a[2], a[3], a[4], 0, 1 }
		end
		-- the unwrapped angles drift by whole turns: shift each channel by whole turns toward 0 (the same
		-- rotation at every key, so no pop)
		for i = 2, 4 do
			local lo, hi = math.huge, -math.huge
			for _, k in keys do
				lo, hi = math.min(lo, k[i]), math.max(hi, k[i])
			end
			local turn = 360 * math.floor((lo + hi) / 720 + 0.5)
			if turn ~= 0 then
				for _, k in keys do
					k[i] -= turn
				end
			end
		end
		joints[j] = keys
	end
	return { dur = clip.dur, loop = clip.loop, joints = joints }
end

-- how far apart the two grips are from the weapon's gap in a pose (studs), for the tests: the left grip's
-- distance from its spot along the weapon from the right grip
function AnimIK.miss(arm: Arm, angs: { [string]: V }, aim: V, gap: number): number
	local want = AnimIK.target(arm, angs, aim, gap)
	local got = AnimIK.hand(arm, "L", angs.LeftShoulder, angs.LeftElbow, angs.LeftWrist)
	return len(sub(want, got))
end

return AnimIK
