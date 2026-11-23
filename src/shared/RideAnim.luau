--!strict
-- RideAnim: the surf and carry poses (nate, 2026-11-23, Everything Left 879; Config.Move.feel.surf and .carry,
-- Shared.RideMath), merged into Shared.HeroAnim's clip table (HeroAnim asserts no name is taken twice). Same
-- conventions as HeroAnim, ClimbAnim and FeelAnim: degrees in each joint's frame, the 5th number a height offset (Root
-- only); on a shoulder or hip +x swings the limb forward and up, on an elbow +x bends the forearm forward, on a knee
-- -x bends the shin back; on the waist +x leans back; on the neck +x looks up; left limbs go outward with -z, right
-- ones with +z.
-- Modes (MoveController's, the Move attribute others read; appended to HeroAnim.MODES in this order):
--   surf       riding a car or tram roof standing: a wide surfer's stance side on, knees bent, arms out for balance,
--              a small sway with the ride
--   surfLow    crouched on the roof holding on: low on the heels, one hand flat on the roof, the other out
--   carried    hanging under a flying squadmate's arms: the arms up over the head held by the wrists, the legs
--              swinging loose
--   carrying   flying with a squadmate held under: both arms down and forward gripping, the legs trailing
-- PLACEHOLDER ANIMATION: code animation (hand-keyed poses like the rest of HeroAnim) until real animations are uploaded.
-- Pure: no Roblox types, so Lune tests read it.

local RideAnim = {}

type Key = { number }
type Clip = { dur: number, loop: boolean?, joints: { [string]: { Key } } }

local function K(t: number, rx: number?, ry: number?, rz: number?, py: number?): Key
	return { t, rx or 0, ry or 0, rz or 0, py or 0 }
end
local function hold(rx: number?, ry: number?, rz: number?, py: number?): { Key }
	return { K(0, rx, ry, rz, py) }
end

local C: { [string]: Clip } = {}

-- surfing standing: side on (the waist turned), feet wide, knees bent, arms out, a slow sway
C.surf = {
	dur = 1.4,
	loop = true,
	joints = {
		Waist = { K(0, -6, 50, 0), K(0.7, -8, 54, 4), K(1.4, -6, 50, 0) },
		Neck = hold(4, -46),
		RightShoulder = { K(0, 10, 0, 78), K(0.7, 14, 0, 70), K(1.4, 10, 0, 78) },
		RightElbow = hold(16),
		LeftShoulder = { K(0, 10, 0, -70), K(0.7, 6, 0, -78), K(1.4, 10, 0, -70) },
		LeftElbow = hold(16),
		RightHip = hold(34, 0, 18),
		RightKnee = hold(-52),
		RightAnkle = hold(14),
		LeftHip = hold(34, 0, -18),
		LeftKnee = hold(-52),
		LeftAnkle = hold(14),
		Root = { K(0, 0, 0, 0, -0.7), K(0.7, 0, 0, 3, -0.8), K(1.4, 0, 0, 0, -0.7) },
	},
}

-- crouched, holding on: down on the heels, the right hand flat on the roof, the left out behind
C.surfLow = {
	dur = 0.6,
	loop = true,
	joints = {
		Waist = hold(-34, 20),
		Neck = hold(28, -14),
		RightShoulder = hold(40, 0, 10),
		RightElbow = hold(10),
		RightWrist = hold(-40),
		LeftShoulder = { K(0, -20, 0, -60), K(0.3, -16, 0, -64), K(0.6, -20, 0, -60) },
		LeftElbow = hold(20),
		RightHip = hold(96, 0, 14),
		RightKnee = hold(-120),
		RightAnkle = hold(26),
		LeftHip = hold(80, 0, -16),
		LeftKnee = hold(-130),
		LeftAnkle = hold(30),
		Root = hold(0, 0, 0, -1.6),
	},
}

-- carried: arms straight up (held by the wrists), the body hanging, the legs swinging loose
C.carried = {
	dur = 1.6,
	loop = true,
	joints = {
		RightShoulder = { K(0, 172, 0, 10), K(0.8, 176, 0, 6), K(1.6, 172, 0, 10) },
		RightElbow = hold(6),
		LeftShoulder = { K(0, 172, 0, -10), K(0.8, 176, 0, -6), K(1.6, 172, 0, -10) },
		LeftElbow = hold(6),
		Waist = hold(-4),
		Neck = hold(-10),
		RightHip = { K(0, 14), K(0.8, -10), K(1.6, 14) },
		RightKnee = { K(0, -20), K(0.8, -8), K(1.6, -20) },
		LeftHip = { K(0, -10), K(0.8, 14), K(1.6, -10) },
		LeftKnee = { K(0, -8), K(0.8, -20), K(1.6, -8) },
		RightAnkle = hold(-26),
		LeftAnkle = hold(-26),
	},
}

-- carrying: the flight pose with both arms down and forward gripping the mate's wrists under the chest
C.carrying = {
	dur = 1.6,
	loop = true,
	joints = {
		RightShoulder = { K(0, -8, 0, 14), K(0.8, -4, 0, 12), K(1.6, -8, 0, 14) },
		RightElbow = hold(30),
		LeftShoulder = { K(0, -8, 0, -14), K(0.8, -4, 0, -12), K(1.6, -8, 0, -14) },
		LeftElbow = hold(30),
		Waist = hold(8),
		Neck = hold(30),
		RightHip = { K(0, -4), K(0.8, -10), K(1.6, -4) },
		RightKnee = { K(0, -12), K(0.8, -24), K(1.6, -12) },
		LeftHip = { K(0, -8), K(0.8, -2), K(1.6, -8) },
		LeftKnee = { K(0, -26), K(0.8, -12), K(1.6, -26) },
		RightAnkle = hold(-30),
		LeftAnkle = hold(-30),
	},
}

RideAnim.CLIPS = C

-- the modes (appended to HeroAnim.MODES after FeelAnim's, never reordered)
RideAnim.MODES = { "surf", "surfLow", "carried", "carrying" }

-- the ones in the air (a landing after them plays its landing one-shot)
RideAnim.AIRBORNE = { surf = true, surfLow = true, carried = true, carrying = true }

return RideAnim
