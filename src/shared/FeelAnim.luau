--!strict
-- FeelAnim: the feel moves' clips (nate, 2026-11-23, Everything Left 879; Config.Move.feel, Shared.FeelMath), merged
-- into Shared.HeroAnim's clip table (HeroAnim asserts no name is taken twice). Same conventions as HeroAnim and
-- ClimbAnim: degrees in each joint's frame, the 5th number a height offset (Root only); on a shoulder or hip +x
-- swings the limb forward and up, on an elbow +x bends the forearm forward, on a knee -x bends the shin back; on the
-- waist +x leans back; on the neck +x looks up; left limbs go outward with -z, right ones with +z.
-- Modes (MoveController's, the Move attribute others read; appended to HeroAnim.MODES in this order):
--   powerSlide   the power slide: leaning back low, the lead leg out straight, the other tucked under, one hand
--                trailing on the street, the other arm up for balance (MoveController leans the body back too); its
--                own name, so Super-speed's old "slide" (removed 2026-11-19) stays retired
--   feelRoll     the landing roll: a tucked forward roll, one whole turn of the Root, up running
--   feelVault    the hand-plant vault: a hand on the top, the legs swung through sideways (a speed vault)
--   wallHop      the wall kick-jump: one foot pushing off behind, the arms thrown up and out
--   poleSwing    the lamp-post swing: one arm locked out on the pole, the body leaning out, the legs flung round
--   dolphin      the dolphin leap: arms together overhead, the body arched, the legs together (a dive arc)
--   poundBounce  the pound's bounce: a tucked spring off the crater, arms up, a half turn
--   poleSwingL   the pole swing with the pole on the left (poleSwing mirrored; a display mode HeroAnimator picks)
-- PLACEHOLDER ANIMATION: code animation (hand-keyed poses like the rest of HeroAnim) until real animations are uploaded.
-- Pure: no Roblox types, so Lune tests read it.

local FeelAnim = {}

type Key = { number }
type Clip = { dur: number, loop: boolean?, joints: { [string]: { Key } } }

local function K(t: number, rx: number?, ry: number?, rz: number?, py: number?): Key
	return { t, rx or 0, ry or 0, rz or 0, py or 0 }
end
local function hold(rx: number?, ry: number?, rz: number?, py: number?): { Key }
	return { K(0, rx, ry, rz, py) }
end

local C: { [string]: Clip } = {}

-- The power slide (held while it lasts): the body already leans back (MoveController); the right leg out straight
-- ahead, the left knee folded under it, the left hand trailing on the street, the right arm up for balance, the head
-- up to see where it goes; a small judder so it reads as scraping along
C.powerSlide = {
	dur = 0.3,
	loop = true,
	joints = {
		RightHip = { K(0, 74, 0, 6), K(0.15, 70, 0, 6), K(0.3, 74, 0, 6) },
		RightKnee = hold(-6),
		RightAnkle = hold(-20),
		LeftHip = hold(40, 0, -16),
		LeftKnee = hold(-118),
		LeftAnkle = hold(-10),
		LeftShoulder = { K(0, -30, 0, -40), K(0.15, -26, 0, -44), K(0.3, -30, 0, -40) },
		LeftElbow = hold(10),
		RightShoulder = hold(120, 0, 40),
		RightElbow = hold(30),
		Waist = hold(-18),
		Neck = hold(-34),
		Root = { K(0, 0, 0, 0, 0), K(0.15, 0, 0, 2, 0.05), K(0.3, 0, 0, 0, 0) },
	},
}

-- The landing roll (Config.Move.feel.roll.time): tuck on touchdown, one forward turn of the Root, open out running
C.feelRoll = {
	dur = 0.5,
	joints = {
		Root = { K(0, 0, 0, 0, -0.6), K(0.25, -180, 0, 0, -1.1), K(0.5, -360, 0, 0, 0) },
		RightShoulder = { K(0, 80, 0, 20), K(0.12, 110, 0, 20), K(0.38, 110, 0, 20), K(0.5, 40, 0, 30) },
		LeftShoulder = { K(0, 80, 0, -20), K(0.12, 110, 0, -20), K(0.38, 110, 0, -20), K(0.5, 40, 0, -30) },
		RightElbow = { K(0, 60), K(0.12, 110), K(0.38, 110), K(0.5, 40) },
		LeftElbow = { K(0, 60), K(0.12, 110), K(0.38, 110), K(0.5, 40) },
		Waist = { K(0, -30), K(0.12, -50), K(0.38, -50), K(0.5, -14) },
		Neck = { K(0, -20), K(0.12, -40), K(0.38, -40), K(0.5, 0) },
		RightHip = { K(0, 60), K(0.12, 120), K(0.38, 120), K(0.5, 40) },
		LeftHip = { K(0, 40), K(0.12, 120), K(0.38, 120), K(0.5, -10) },
		RightKnee = { K(0, -70), K(0.12, -140), K(0.38, -140), K(0.5, -60) },
		LeftKnee = { K(0, -50), K(0.12, -140), K(0.38, -140), K(0.5, -20) },
	},
}

-- The hand-plant vault (Config.Move.feel.vault.time): reach for the top, the left hand planted, the legs swung
-- through to the right side, the body tipped over the planted arm, then land running
C.feelVault = {
	dur = 0.34,
	joints = {
		LeftShoulder = { K(0, 90, 0, -10), K(0.1, 60, 0, -20), K(0.22, 20, 0, -30), K(0.34, 30, 0, -20) },
		LeftElbow = { K(0, 20), K(0.1, 4), K(0.22, 4), K(0.34, 20) },
		RightShoulder = { K(0, 100, 0, 20), K(0.1, 140, 0, 60), K(0.22, 150, 0, 70), K(0.34, 40, 0, 30) },
		RightElbow = hold(24),
		Waist = { K(0, -14), K(0.1, -20, 0, 18), K(0.22, -10, 0, 24), K(0.34, -6) },
		Neck = { K(0, 10), K(0.1, -10), K(0.34, 0) },
		RightHip = { K(0, 30), K(0.1, 96, 0, 40), K(0.22, 96, 0, 50), K(0.34, 20) },
		LeftHip = { K(0, 10), K(0.1, 86, 0, 30), K(0.22, 90, 0, 40), K(0.34, 40) },
		RightKnee = { K(0, -40), K(0.1, -30), K(0.22, -20), K(0.34, -40) },
		LeftKnee = { K(0, -60), K(0.1, -50), K(0.22, -40), K(0.34, -70) },
		Root = { K(0, 0), K(0.11, 0, 0, -26, 0.2), K(0.22, 0, 0, -18, 0.2), K(0.34, 0) },
	},
}

-- The wall kick-jump: the push-off leg straight back, the other knee driving up, both arms flung up and out
C.wallHop = {
	dur = 0.3,
	joints = {
		RightHip = { K(0, -40), K(0.12, -30), K(0.3, 10) },
		RightKnee = { K(0, -10), K(0.12, -20), K(0.3, -40) },
		LeftHip = { K(0, 80), K(0.12, 90), K(0.3, 40) },
		LeftKnee = { K(0, -100), K(0.12, -90), K(0.3, -50) },
		RightShoulder = { K(0, 60, 0, 50), K(0.12, 150, 0, 40), K(0.3, 120, 0, 40) },
		LeftShoulder = { K(0, 60, 0, -50), K(0.12, 150, 0, -40), K(0.3, 120, 0, -40) },
		RightElbow = hold(20),
		LeftElbow = hold(20),
		Waist = { K(0, 10), K(0.12, 16), K(0.3, 4) },
		Neck = hold(24),
		Root = { K(0, 0), K(0.12, 0, 0, 0, 0.2), K(0.3, 0) },
	},
}

-- The lamp-post swing (held while it lasts): the right hand locked on the pole straight out to the side (the body
-- turns so that side faces the pole: MoveController), the body leaning out, the legs together flung round
C.poleSwing = {
	dur = 0.5,
	loop = true,
	joints = {
		RightShoulder = hold(10, 0, 96),
		RightElbow = hold(4),
		LeftShoulder = { K(0, 40, 0, -60), K(0.25, 50, 0, -70), K(0.5, 40, 0, -60) },
		LeftElbow = hold(30),
		Waist = hold(4, 0, -12),
		Neck = hold(10, 20),
		RightHip = { K(0, 30, 0, 20), K(0.25, 40, 0, 24), K(0.5, 30, 0, 20) },
		LeftHip = { K(0, 20, 0, 10), K(0.25, 30, 0, 14), K(0.5, 20, 0, 10) },
		RightKnee = hold(-30),
		LeftKnee = hold(-50),
		RightAnkle = hold(-20),
		LeftAnkle = hold(-20),
	},
}

-- The dolphin leap (held through the arc): arms together overhead, the back arched, legs together, toes pointed
C.dolphin = {
	dur = 0.8,
	loop = true,
	joints = {
		RightShoulder = { K(0, 172, 0, 6), K(0.4, 168, 0, 8), K(0.8, 172, 0, 6) },
		LeftShoulder = { K(0, 172, 0, -6), K(0.4, 168, 0, -8), K(0.8, 172, 0, -6) },
		RightElbow = hold(4),
		LeftElbow = hold(4),
		Waist = { K(0, 18), K(0.4, 10), K(0.8, 18) },
		Neck = hold(10),
		RightHip = { K(0, -16), K(0.4, -6), K(0.8, -16) },
		LeftHip = { K(0, -16), K(0.4, -6), K(0.8, -16) },
		RightKnee = { K(0, -14), K(0.4, -24), K(0.8, -14) },
		LeftKnee = { K(0, -14), K(0.4, -24), K(0.8, -14) },
		RightAnkle = hold(-40),
		LeftAnkle = hold(-40),
	},
}

-- The pound's bounce: a tucked spring off the crater with the fists up, a half front turn, then open out
C.poundBounce = {
	dur = 0.6,
	joints = {
		Root = { K(0, 0), K(0.3, -200, 0, 0, 0.4), K(0.6, -360, 0, 0, 0) },
		RightShoulder = { K(0, 160, 0, 20), K(0.2, 110, 0, 20), K(0.45, 110, 0, 20), K(0.6, 140, 0, 30) },
		LeftShoulder = { K(0, 160, 0, -20), K(0.2, 110, 0, -20), K(0.45, 110, 0, -20), K(0.6, 140, 0, -30) },
		RightElbow = { K(0, 20), K(0.2, 100), K(0.45, 100), K(0.6, 30) },
		LeftElbow = { K(0, 20), K(0.2, 100), K(0.45, 100), K(0.6, 30) },
		Waist = { K(0, 10), K(0.2, -40), K(0.45, -40), K(0.6, 0) },
		RightHip = { K(0, 10), K(0.2, 110), K(0.45, 110), K(0.6, 30) },
		LeftHip = { K(0, 10), K(0.2, 110), K(0.45, 110), K(0.6, 10) },
		RightKnee = { K(0, -20), K(0.2, -130), K(0.45, -130), K(0.6, -40) },
		LeftKnee = { K(0, -20), K(0.2, -130), K(0.45, -130), K(0.6, -20) },
	},
}

-- the pole on the hero's left: the same swing with the left hand on it (left and right swapped, the angles mirrored)
local function mirror(clip: Clip): Clip
	local out: { [string]: { Key } } = {}
	for name, keys in clip.joints do
		local other = name
		if string.sub(name, 1, 4) == "Left" then
			other = "Right" .. string.sub(name, 5)
		elseif string.sub(name, 1, 5) == "Right" then
			other = "Left" .. string.sub(name, 6)
		end
		local list = {}
		for i, k in keys do
			list[i] = { k[1], k[2], -k[3], -k[4], k[5] }
		end
		out[other] = list
	end
	return { dur = clip.dur, loop = clip.loop, joints = out }
end
C.poleSwingL = mirror(C.poleSwing)

FeelAnim.CLIPS = C

-- the feel moves' modes (appended to HeroAnim.MODES after ClimbAnim's, never reordered)
FeelAnim.MODES =
	{ "powerSlide", "feelRoll", "feelVault", "wallHop", "poleSwing", "dolphin", "poundBounce", "poleSwingL" }

-- the ones in the air (a landing after them plays its landing one-shot)
FeelAnim.AIRBORNE = {
	feelVault = true,
	wallHop = true,
	poleSwing = true,
	poleSwingL = true,
	dolphin = true,
	poundBounce = true,
}

return FeelAnim
