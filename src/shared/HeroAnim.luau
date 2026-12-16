--!strict
-- HeroAnim: the heroes' core animations as data (overhaul plan step 2: idle, run, fly, combo, cast, hit), and
-- the maths that samples them. Roblox's default Animate keeps the ground idle, walk, run and jump; these
-- clips cover everything it has no animation for: flight, hover, glide, leaps, dashes, swings, wall
-- runs, rides, swimming, the Downed kneel, every power cast, every weapon's combo and moves, the windup and
-- the flinch when hit. HeroAnimator (client) plays them on every hero by writing Motor6D.Transform after the
-- Animator, so nothing needs uploading and they work on the blocky R15 rig (and any R15 avatar).
-- A clip only moves the joints it lists (that is its mask): a cast moves the arms and torso and leaves the
-- legs to the walk or the flight pose underneath.
-- Angles are degrees in the joint's frame (the rig's attachments are axis-aligned): on a shoulder or hip +x
-- swings the limb forward and up; on an elbow +x bends the forearm forward, on a knee -x bends the shin
-- back; on the waist +x leans back and -x forward, +y turns the chest left; on the neck +x looks up. Left limbs
-- go outward with -z, right limbs with +z. The 5th number is a height offset in studs (Root only: kneeling).
-- PLACEHOLDER ANIMATION: hand-keyed poses until real animations are made and uploaded (Tasks.md).
-- Pure: no Roblox types, so Lune tests it.

local HeroAnim = {}

export type Key = { number } -- { t, rx, ry, rz, py?, linear? } (a 6th of 1: linear to the next key)
export type Clip = { dur: number, loop: boolean?, joints: { [string]: { Key } } }
export type Angles = { [string]: { number } } -- joint -> { rx, ry, rz, py }

-- MoveController's modes, as sent to the server (the Move attribute other devices read): never reorder
HeroAnim.MODES = {
	"ground",
	"air",
	"charge",
	"dash",
	"fly",
	"glide",
	"pound",
	"ride",
	"retired", -- was Super-speed's slide (removed 2026-11-19); the slot stays so the indexes after it never shift
	"swing",
	"water",
	"wall",
	"wallrun",
	-- appended by the animation pass (2026-11-19): display modes only HeroAnimator sends (a zip, grapple or launch
	-- arc is MoveController's dash; swimming is the ground mode in the water)
	"arc",
	"swim",
	-- appended by move-2 (2026-11-19): the Hulk climb (climb, bound, climbVault), the Acrobat's crawl and flip
	-- (Shared.ClimbAnim.MODES, in this order)
	"climb",
	"bound",
	"crawl",
	"flip",
	"climbVault",
	-- appended 2026-11-23: Flight rank 5's Barrel Roll (MoveController's dash while it rolls; HeroAnimator sends it)
	"barrelRoll",
	-- appended by the feel moves (2026-11-23, EL 879): the power slide, landing roll, vault, wall kick-jump, pole
	-- swing, dolphin leap and pound bounce (Shared.FeelAnim.MODES, in this order)
	"powerSlide",
	"feelRoll",
	"feelVault",
	"wallHop",
	"poleSwing",
	"dolphin",
	"poundBounce",
	"poleSwingL",
	-- appended by car and tram surfing and the hero carry (2026-11-23, EL 879): standing and crouched on a roof, hanging
	-- under a flying squadmate, and flying with one held (Shared.RideAnim.MODES, in this order)
	"surf",
	"surfLow",
	"carried",
	"carrying",
}
HeroAnim.modeIndex = {} :: { [string]: number }
for i, m in HeroAnim.MODES do
	HeroAnim.modeIndex[m] = i
end

-- timing
HeroAnim.fadeIn = 0.06 -- an action blends in this fast
HeroAnim.fadeOut = 0.14 -- and out
HeroAnim.modeBlend = 0.2 -- a mode pose crossfades in this long
HeroAnim.hoverSpeed = 18 -- flying slower than this (studs a second) hovers
HeroAnim.range = 260 -- heroes further away are not animated
HeroAnim.nearRange = 90 -- past this they update every other frame

local function K(t: number, rx: number?, ry: number?, rz: number?, py: number?): Key
	return { t, rx or 0, ry or 0, rz or 0, py or 0 }
end

-- the same pose all through (a held pose)
local function hold(rx: number?, ry: number?, rz: number?, py: number?): { Key }
	return { K(0, rx, ry, rz, py) }
end

-- swap Left and Right and mirror the angles (y and z flip), for the other hand's version of a clip
function HeroAnim.mirror(clip: Clip): Clip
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

local C: { [string]: Clip } = {}

-- Movement poses (loops). Flight: the body is already pitched along the travel direction (MoveController),
-- so "arm forward" is overhead: one fist leads, the other arm trails, legs together with a soft kick.
C.fly = {
	dur = 1.6,
	loop = true,
	joints = {
		RightShoulder = { K(0, 168, 0, 8), K(0.8, 172, 0, 6), K(1.6, 168, 0, 8) },
		RightElbow = hold(4),
		LeftShoulder = { K(0, 12, 0, -14), K(0.8, 18, 0, -12), K(1.6, 12, 0, -14) },
		LeftElbow = hold(14),
		Waist = hold(6),
		Neck = hold(32),
		RightHip = { K(0, -4), K(0.8, -10), K(1.6, -4) },
		RightKnee = { K(0, -10), K(0.8, -22), K(1.6, -10) },
		LeftHip = { K(0, -8), K(0.8, -2), K(1.6, -8) },
		LeftKnee = { K(0, -26), K(0.8, -12), K(1.6, -26) },
		RightAnkle = hold(-30),
		LeftAnkle = hold(-30),
	},
}
C.hover = {
	dur = 2.2,
	loop = true,
	joints = {
		RightShoulder = { K(0, 12, 0, 24), K(1.1, 18, 0, 30), K(2.2, 12, 0, 24) },
		LeftShoulder = { K(0, 12, 0, -24), K(1.1, 18, 0, -30), K(2.2, 12, 0, -24) },
		RightElbow = hold(18),
		LeftElbow = hold(18),
		RightHip = { K(0, 8), K(1.1, 2), K(2.2, 8) },
		LeftHip = { K(0, 0), K(1.1, 10), K(2.2, 0) },
		RightKnee = { K(0, -24), K(1.1, -12), K(2.2, -24) },
		LeftKnee = { K(0, -10), K(1.1, -28), K(2.2, -10) },
		RightAnkle = hold(-25),
		LeftAnkle = hold(-25),
		Neck = hold(-4),
	},
}
-- flying backwards (nate's playtest 2026-11-21: "if im flying and i go backwards i wanna lean back not turn
-- around"): the body faces the camera and leans back (MoveController's omni lean); the arms brace out in front and
-- the legs trail forward under it, a soft kick
C.flyBack = {
	dur = 1.8,
	loop = true,
	joints = {
		RightShoulder = { K(0, 70, 0, 28), K(0.9, 64, 0, 34), K(1.8, 70, 0, 28) },
		LeftShoulder = { K(0, 70, 0, -28), K(0.9, 64, 0, -34), K(1.8, 70, 0, -28) },
		RightElbow = hold(22),
		LeftElbow = hold(22),
		Waist = hold(-10),
		Neck = hold(-8),
		RightHip = { K(0, 34), K(0.9, 26), K(1.8, 34) },
		LeftHip = { K(0, 24), K(0.9, 34), K(1.8, 24) },
		RightKnee = { K(0, -30), K(0.9, -18), K(1.8, -30) },
		LeftKnee = { K(0, -18), K(0.9, -30), K(1.8, -18) },
		RightAnkle = hold(-20),
		LeftAnkle = hold(-20),
	},
}
-- on foot, omnidirectional (nate 2026-11-23: "you still havne't added omnidirectional movement"): the body faces
-- the camera (Config.Move.omni.ground), so walking back backpedals, upright with a slight lean back and short quick
-- steps, and walking sideways side-steps, the lead leg reaching out and the other closing in, a lean into it
C.runBack = {
	dur = 0.56,
	loop = true,
	joints = {
		Waist = hold(6),
		Neck = hold(-4),
		RightShoulder = { K(0, 26, 0, 8), K(0.28, -22, 0, 8), K(0.56, 26, 0, 8) },
		LeftShoulder = { K(0, -22, 0, -8), K(0.28, 26, 0, -8), K(0.56, -22, 0, -8) },
		RightElbow = hold(58),
		LeftElbow = hold(58),
		RightHip = { K(0, -26), K(0.14, 6), K(0.28, 30), K(0.42, 4), K(0.56, -26) },
		LeftHip = { K(0, 30), K(0.14, 4), K(0.28, -26), K(0.42, 6), K(0.56, 30) },
		RightKnee = { K(0, -8), K(0.14, -48), K(0.28, -14), K(0.42, -10), K(0.56, -8) },
		LeftKnee = { K(0, -14), K(0.14, -10), K(0.28, -8), K(0.42, -48), K(0.56, -14) },
		RightAnkle = { K(0, 18), K(0.14, -10), K(0.28, 0), K(0.56, 18) },
		LeftAnkle = { K(0, 0), K(0.28, 18), K(0.42, -10), K(0.56, 0) },
		Root = {
			K(0, 0, 0, 0, -0.06),
			K(0.14, 0, 0, 0, 0.06),
			K(0.28, 0, 0, 0, -0.06),
			K(0.42, 0, 0, 0, 0.06),
			K(0.56, 0, 0, 0, -0.06),
		},
	},
}
C.strafeR = {
	dur = 0.5,
	loop = true,
	joints = {
		Waist = hold(-6, 0, -8),
		Neck = hold(4, 0, 6),
		RightShoulder = { K(0, 10, 0, 24), K(0.25, -6, 0, 14), K(0.5, 10, 0, 24) },
		LeftShoulder = { K(0, -6, 0, -14), K(0.25, 10, 0, -24), K(0.5, -6, 0, -14) },
		RightElbow = hold(46),
		LeftElbow = hold(46),
		RightHip = { K(0, 8, 0, 26), K(0.25, 4, 0, 4), K(0.5, 8, 0, 26) },
		LeftHip = { K(0, 4, 0, 4), K(0.25, 8, 0, -16), K(0.5, 4, 0, 4) },
		RightKnee = { K(0, -14), K(0.12, -40), K(0.25, -12), K(0.5, -14) },
		LeftKnee = { K(0, -12), K(0.25, -14), K(0.37, -40), K(0.5, -12) },
		RightAnkle = hold(0, 0, -10),
		LeftAnkle = hold(0, 0, -6),
		Root = {
			K(0, 0, 0, 0, -0.05),
			K(0.12, 0, 0, 0, 0.07),
			K(0.25, 0, 0, 0, -0.05),
			K(0.37, 0, 0, 0, 0.07),
			K(0.5, 0, 0, 0, -0.05),
		},
	},
}
-- strafeL: strafeR mirrored (left and right swapped, the sideways turns flipped)
C.strafeL = HeroAnim.mirror(C.strafeR)
C.glide = {
	dur = 1.2,
	loop = true,
	joints = {
		RightShoulder = { K(0, -8, 0, 86), K(0.6, -4, 0, 82), K(1.2, -8, 0, 86) },
		LeftShoulder = { K(0, -8, 0, -86), K(0.6, -4, 0, -82), K(1.2, -8, 0, -86) },
		RightElbow = hold(4),
		LeftElbow = hold(4),
		Waist = hold(-8),
		Neck = hold(24),
		RightHip = hold(-6),
		LeftHip = hold(-6),
		RightKnee = hold(-6),
		LeftKnee = hold(-6),
		RightAnkle = hold(-35),
		LeftAnkle = hold(-35),
	},
}
C.air = {
	dur = 1.0,
	loop = true,
	joints = {
		RightShoulder = { K(0, 30, 0, 40), K(0.5, 40, 0, 46), K(1, 30, 0, 40) },
		LeftShoulder = { K(0, 30, 0, -40), K(0.5, 40, 0, -46), K(1, 30, 0, -40) },
		RightElbow = hold(30),
		LeftElbow = hold(30),
		RightHip = hold(38),
		LeftHip = hold(18),
		RightKnee = hold(-58),
		LeftKnee = hold(-36),
		Neck = hold(-6),
	},
}
C.dash = {
	dur = 0.5,
	loop = true,
	joints = {
		Waist = hold(-24),
		Neck = hold(18),
		RightShoulder = hold(-44, 0, 16),
		LeftShoulder = hold(-44, 0, -16),
		RightElbow = hold(10),
		LeftElbow = hold(10),
		RightHip = hold(34),
		LeftHip = hold(-30),
		RightKnee = hold(-20),
		LeftKnee = hold(-40),
	},
}
-- Barrel Roll (Flight rank 5, 2026-11-23; Config.Move.moves.barrelRoll.time long): a full turn about the flight
-- axis (Root's roll, rz), tucked tight as it spins (arms in to the chest, knees up), opening out at the end;
-- barrelRollL is the roll to the left
C.barrelRoll = {
	dur = 0.32,
	joints = {
		Root = { K(0, 0, 0, 0), K(0.16, 0, 0, -180), K(0.32, 0, 0, -360) },
		RightShoulder = { K(0, 20, 0, 30), K(0.06, 40, 0, -20), K(0.26, 40, 0, -20), K(0.32, 20, 0, 30) },
		LeftShoulder = { K(0, 20, 0, -30), K(0.06, 40, 0, 20), K(0.26, 40, 0, 20), K(0.32, 20, 0, -30) },
		RightElbow = { K(0, 30), K(0.06, 110), K(0.26, 110), K(0.32, 30) },
		LeftElbow = { K(0, 30), K(0.06, 110), K(0.26, 110), K(0.32, 30) },
		Waist = { K(0, -10), K(0.06, -24), K(0.26, -24), K(0.32, -10) },
		Neck = { K(0, 0), K(0.06, -16), K(0.26, -16), K(0.32, 0) },
		RightHip = { K(0, 10), K(0.06, 60), K(0.26, 60), K(0.32, 10) },
		LeftHip = { K(0, 10), K(0.06, 60), K(0.26, 60), K(0.32, 10) },
		RightKnee = { K(0, -20), K(0.06, -90), K(0.26, -90), K(0.32, -20) },
		LeftKnee = { K(0, -20), K(0.06, -90), K(0.26, -90), K(0.32, -20) },
	},
}
C.barrelRollL = HeroAnim.mirror(C.barrelRoll)
C.charge = { -- a shoulder barge
	dur = 0.5,
	loop = true,
	joints = {
		Waist = hold(-30, -20),
		Neck = hold(22),
		RightShoulder = hold(56, 0, 34),
		RightElbow = hold(70),
		LeftShoulder = hold(-30, 0, -20),
		LeftElbow = hold(30),
		RightHip = { K(0, 40), K(0.25, -30), K(0.5, 40) },
		LeftHip = { K(0, -30), K(0.25, 40), K(0.5, -30) },
		RightKnee = { K(0, -30), K(0.25, -70), K(0.5, -30) },
		LeftKnee = { K(0, -70), K(0.25, -30), K(0.5, -70) },
	},
}
C.pound = {
	dur = 0.6,
	loop = true,
	joints = {
		RightShoulder = hold(170, 0, 10),
		LeftShoulder = hold(170, 0, -10),
		RightElbow = hold(20),
		LeftElbow = hold(20),
		Waist = hold(-12),
		RightHip = hold(60),
		LeftHip = hold(60),
		RightKnee = hold(-80),
		LeftKnee = hold(-80),
	},
}
C.swing = {
	dur = 1.4,
	loop = true,
	joints = {
		RightShoulder = hold(178, 0, 4),
		RightElbow = hold(6),
		LeftShoulder = { K(0, 20, 0, -50), K(0.7, 40, 0, -40), K(1.4, 20, 0, -50) },
		LeftElbow = hold(30),
		RightHip = { K(0, 30), K(0.7, 50), K(1.4, 30) },
		LeftHip = { K(0, 50), K(0.7, 24), K(1.4, 50) },
		RightKnee = { K(0, -40), K(0.7, -20), K(1.4, -40) },
		LeftKnee = { K(0, -20), K(0.7, -50), K(1.4, -20) },
		Neck = hold(10),
	},
}
C.wall = { -- climbing
	dur = 0.8,
	loop = true,
	joints = {
		RightShoulder = { K(0, 160, 0, 10), K(0.4, 110, 0, 14), K(0.8, 160, 0, 10) },
		LeftShoulder = { K(0, 110, 0, -14), K(0.4, 160, 0, -10), K(0.8, 110, 0, -14) },
		RightElbow = { K(0, 20), K(0.4, 70), K(0.8, 20) },
		LeftElbow = { K(0, 70), K(0.4, 20), K(0.8, 70) },
		RightHip = { K(0, 10), K(0.4, 50), K(0.8, 10) },
		LeftHip = { K(0, 50), K(0.4, 10), K(0.8, 50) },
		RightKnee = { K(0, -20), K(0.4, -80), K(0.8, -20) },
		LeftKnee = { K(0, -80), K(0.4, -20), K(0.8, -80) },
		Neck = hold(16),
	},
}
-- (2026-12-16, nate: "i want superspeed to run up buildings instead of crawl") Super-speed up a wall: the sprint's
-- stride with the body laid back off the face (Root +x leans back), the feet striking the wall, the chest to the sky
-- and the head looking up the wall; MoveController holds the body Move.mobility.speed.wallLean.off studs out
C.wallSprint = {
	dur = 0.3,
	loop = true,
	joints = {
		Root = hold(78),
		Waist = hold(-14),
		Neck = hold(-30),
		RightShoulder = { K(0, -60, 0, 8), K(0.15, 70, 0, 8), K(0.3, -60, 0, 8) },
		LeftShoulder = { K(0, 70, 0, -8), K(0.15, -60, 0, -8), K(0.3, 70, 0, -8) },
		RightElbow = hold(90),
		LeftElbow = hold(90),
		RightHip = { K(0, 75), K(0.15, -20), K(0.3, 75) },
		LeftHip = { K(0, -20), K(0.15, 75), K(0.3, -20) },
		RightKnee = { K(0, -20), K(0.075, -70), K(0.15, -100), K(0.225, -60), K(0.3, -20) },
		LeftKnee = { K(0, -100), K(0.075, -60), K(0.15, -20), K(0.225, -70), K(0.3, -100) },
	},
}
C.wallrun = { -- a sprint, leaning off the wall
	dur = 0.5,
	loop = true,
	joints = {
		Waist = hold(-16),
		RightShoulder = { K(0, -50, 0, 8), K(0.25, 60, 0, 8), K(0.5, -50, 0, 8) },
		LeftShoulder = { K(0, 60, 0, -8), K(0.25, -50, 0, -8), K(0.5, 60, 0, -8) },
		RightElbow = hold(80),
		LeftElbow = hold(80),
		RightHip = { K(0, 55), K(0.25, -30), K(0.5, 55) },
		LeftHip = { K(0, -30), K(0.25, 55), K(0.5, -30) },
		RightKnee = { K(0, -20), K(0.25, -90), K(0.5, -20) },
		LeftKnee = { K(0, -90), K(0.25, -20), K(0.5, -90) },
	},
}
C.ride = { -- standing on a jet, rock, board or rail: a surf stance
	dur = 2.0,
	loop = true,
	joints = {
		Waist = hold(-6, 30),
		Neck = hold(0, -30),
		RightShoulder = { K(0, 10, 0, 50), K(1, 16, 0, 56), K(2, 10, 0, 50) },
		LeftShoulder = { K(0, 10, 0, -50), K(1, 16, 0, -56), K(2, 10, 0, -50) },
		RightHip = hold(20, 0, 12),
		LeftHip = hold(-10, 0, -12),
		RightKnee = { K(0, -30), K(1, -38), K(2, -30) },
		LeftKnee = { K(0, -24), K(1, -32), K(2, -24) },
	},
}
C.water = { -- a front crawl
	dur = 1.4,
	loop = true,
	joints = {
		RightShoulder = { K(0, 180, 0, 10), K(0.7, 0, 0, 20), K(1.4, 180, 0, 10) },
		LeftShoulder = { K(0, 0, 0, -20), K(0.7, 180, 0, -10), K(1.4, 0, 0, -20) },
		RightElbow = hold(16),
		LeftElbow = hold(16),
		Neck = hold(34),
		RightHip = { K(0, 14), K(0.35, -14), K(0.7, 14), K(1.05, -14), K(1.4, 14) },
		LeftHip = { K(0, -14), K(0.35, 14), K(0.7, -14), K(1.05, 14), K(1.4, -14) },
		RightAnkle = hold(-40),
		LeftAnkle = hold(-40),
	},
}
-- Downed: kneeling on one knee (still), or slumped while crawling away (moving)
C.downed = {
	dur = 2.0,
	loop = true,
	joints = {
		Root = hold(0, 0, 0, -0.95),
		Waist = { K(0, -22), K(1, -26), K(2, -22) },
		Neck = hold(-16),
		RightHip = hold(88),
		RightKnee = hold(-88),
		LeftHip = hold(-4),
		LeftKnee = hold(-96),
		LeftAnkle = hold(-60),
		RightShoulder = hold(36, 0, 8),
		RightElbow = hold(40),
		LeftShoulder = hold(24, 0, -10),
		LeftElbow = hold(70),
	},
}
C.downedMove = {
	dur = 2.0,
	loop = true,
	joints = {
		Waist = { K(0, -26), K(1, -30), K(2, -26) },
		Neck = hold(-14),
		LeftShoulder = hold(36, 0, -6),
		LeftElbow = hold(80),
		RightShoulder = hold(10, 0, 14),
	},
}

-- Actions (one-shots). Power combos: alternate hands, the third hit lands harder.
C.punch = {
	dur = 0.28,
	joints = {
		RightShoulder = { K(0, 30, 0, 20), K(0.07, 92, 0, 6), K(0.16, 88, 0, 6), K(0.28, 30, 0, 20) },
		RightElbow = { K(0, 90), K(0.07, 4), K(0.16, 8), K(0.28, 90) },
		LeftShoulder = hold(56, 0, -8),
		LeftElbow = hold(110),
		Waist = { K(0, 0, 10), K(0.07, -6, -26), K(0.28, 0, 0) },
	},
}
C.uppercut = {
	dur = 0.36,
	joints = {
		RightShoulder = { K(0, -10, 0, 20), K(0.1, 150, 0, 10), K(0.22, 140, 0, 10), K(0.36, 20, 0, 20) },
		RightElbow = { K(0, 100), K(0.1, 40), K(0.36, 90) },
		LeftShoulder = hold(56, 0, -8),
		LeftElbow = hold(110),
		Waist = { K(0, -14, 14), K(0.1, 12, -20), K(0.36, 0, 0) },
		Neck = { K(0, 0), K(0.1, 14), K(0.36, 0) },
	},
}
C.kick = {
	dur = 0.4,
	joints = {
		RightHip = { K(0, 0), K(0.12, 92, 0, 10), K(0.24, 86, 0, 10), K(0.4, 0) },
		RightKnee = { K(0, -60), K(0.12, -4), K(0.24, -10), K(0.4, 0) },
		Waist = { K(0, 0), K(0.12, 18, -10), K(0.4, 0) },
		RightShoulder = hold(30, 0, 30),
		LeftShoulder = hold(40, 0, -30),
		LeftElbow = hold(90),
	},
}
-- an open palm thrust forward: bolts, beams, chains and cones
C.blast = {
	dur = 0.42,
	joints = {
		RightShoulder = { K(0, 60, 0, 20), K(0.08, 94, 0, 0), K(0.28, 92, 0, 0), K(0.42, 40, 0, 12) },
		RightElbow = { K(0, 60), K(0.08, 0), K(0.42, 30) },
		RightWrist = { K(0, 0), K(0.08, 60), K(0.42, 0) },
		LeftShoulder = hold(20, 0, -16),
		Waist = { K(0, 0, 14), K(0.08, -4, -22), K(0.42, 0, 0) },
	},
}
C.blast2 = { -- both hands: supers and big beams
	dur = 0.75,
	joints = {
		RightShoulder = { K(0, 40, 0, 40), K(0.18, 92, 0, 6), K(0.6, 92, 0, 6), K(0.75, 40, 0, 20) },
		LeftShoulder = { K(0, 40, 0, -40), K(0.18, 92, 0, -6), K(0.6, 92, 0, -6), K(0.75, 40, 0, -20) },
		RightElbow = { K(0, 90), K(0.18, 0), K(0.75, 30) },
		LeftElbow = { K(0, 90), K(0.18, 0), K(0.75, 30) },
		RightWrist = { K(0, 0), K(0.18, 60), K(0.75, 0) },
		LeftWrist = { K(0, 0), K(0.18, 60), K(0.75, 0) },
		Waist = { K(0, 10), K(0.18, -12), K(0.75, 0) },
		Neck = hold(6),
	},
}
C.channel = { -- a held beam (channels loop this until they end)
	dur = 1.0,
	loop = true,
	joints = {
		RightShoulder = { K(0, 92, 0, 2), K(0.5, 90, 0, 4), K(1, 92, 0, 2) },
		RightElbow = hold(2),
		RightWrist = hold(60),
		LeftShoulder = hold(80, 0, 20),
		LeftElbow = hold(40),
		Waist = hold(-4, -18),
	},
}
C.nova = { -- arms flung out: novas, bursts and areas around you
	dur = 0.55,
	joints = {
		RightShoulder = { K(0, 50, 0, 10), K(0.1, 10, 0, 96), K(0.4, 10, 0, 92), K(0.55, 0, 0, 20) },
		LeftShoulder = { K(0, 50, 0, -10), K(0.1, 10, 0, -96), K(0.4, 10, 0, -92), K(0.55, 0, 0, -20) },
		RightElbow = { K(0, 110), K(0.1, 4), K(0.55, 20) },
		LeftElbow = { K(0, 110), K(0.1, 4), K(0.55, 20) },
		Waist = { K(0, -16), K(0.1, 16), K(0.55, 0) },
		Neck = { K(0, -10), K(0.1, 18), K(0.55, 0) },
	},
}
C.slam = { -- both fists overhead, then down into the ground
	dur = 0.55,
	joints = {
		RightShoulder = { K(0, 170, 0, 10), K(0.16, 172, 0, 10), K(0.3, 50, 0, 10), K(0.55, 20, 0, 14) },
		LeftShoulder = { K(0, 170, 0, -10), K(0.16, 172, 0, -10), K(0.3, 50, 0, -10), K(0.55, 20, 0, -14) },
		RightElbow = { K(0, 30), K(0.3, 0), K(0.55, 20) },
		LeftElbow = { K(0, 30), K(0.3, 0), K(0.55, 20) },
		Waist = { K(0, 14), K(0.16, 16), K(0.3, -40), K(0.55, 0) },
		Neck = { K(0, 16), K(0.3, -10), K(0.55, 0) },
	},
}
C.buff = { -- the power-up flex: buffs, summons, fields, shields
	dur = 0.65,
	joints = {
		RightShoulder = { K(0, 20, 0, 20), K(0.15, 10, 0, 84), K(0.5, 10, 0, 84), K(0.65, 10, 0, 20) },
		LeftShoulder = { K(0, 20, 0, -20), K(0.15, 10, 0, -84), K(0.5, 10, 0, -84), K(0.65, 10, 0, -20) },
		RightElbow = { K(0, 20), K(0.15, 120), K(0.5, 124), K(0.65, 20) },
		LeftElbow = { K(0, 20), K(0.15, 120), K(0.5, 124), K(0.65, 20) },
		Waist = { K(0, 0), K(0.15, 8), K(0.65, 0) },
		Neck = { K(0, 0), K(0.15, 12), K(0.65, 0) },
	},
}
C.lunge = { -- dashes and leaps at a target
	dur = 0.45,
	joints = {
		Waist = { K(0, 10), K(0.1, -24), K(0.45, 0) },
		RightShoulder = { K(0, -20, 0, 20), K(0.1, 94, 0, 4), K(0.45, 20, 0, 14) },
		RightElbow = { K(0, 80), K(0.1, 4), K(0.45, 40) },
		LeftShoulder = { K(0, 20), K(0.1, -40, 0, -20), K(0.45, 0, 0, -14) },
		RightHip = { K(0, 0), K(0.1, 40), K(0.45, 0) },
		LeftHip = { K(0, 0), K(0.1, -36), K(0.45, 0) },
		RightKnee = { K(0, 0), K(0.1, -30), K(0.45, 0) },
		LeftKnee = { K(0, 0), K(0.1, -50), K(0.45, 0) },
	},
}
C.windup = { -- charging a cast: the hand drawn back, the chest turned away (held for the cast time)
	dur = 0.3,
	loop = true,
	joints = {
		RightShoulder = hold(-30, 0, 24),
		RightElbow = hold(96),
		LeftShoulder = hold(70, 0, -10),
		LeftElbow = hold(40),
		Waist = hold(-8, 32),
		Neck = hold(0, -24),
	},
}
-- eye beams (2026-11-21, Shared.EyeBeams): a beam power fired from the eyes uses these instead of the hand poses
C.eyeCast =
	{ -- a head-forward stare: the chest leans in, the head juts and snaps back with the shot, arms flung back
		dur = 0.45,
		joints = {
			Waist = { K(0, -6), K(0.05, -16), K(0.12, -10), K(0.45, 0) },
			Neck = { K(0, 4), K(0.05, 12), K(0.1, 18), K(0.45, 0) },
			RightShoulder = { K(0, -10, 0, 14), K(0.05, -34, 0, 22), K(0.45, 0, 0, 6) },
			LeftShoulder = { K(0, -10, 0, -14), K(0.05, -34, 0, -22), K(0.45, 0, 0, -6) },
			RightElbow = { K(0, 30), K(0.05, 50), K(0.45, 10) },
			LeftElbow = { K(0, 30), K(0.05, 50), K(0.45, 10) },
		},
	}
C.eyeChannel = { -- a held eye beam: braced, leaning into it, fists clenched back at the hips (loops)
	dur = 0.6,
	loop = true,
	joints = {
		Waist = { K(0, -12), K(0.3, -14), K(0.6, -12) },
		Neck = { K(0, 10, 2), K(0.3, 12, -2), K(0.6, 10, 2) },
		RightShoulder = hold(-30, 0, 24),
		LeftShoulder = hold(-30, 0, -24),
		RightElbow = hold(60),
		LeftElbow = hold(60),
	},
}
C.eyeWindup = { -- charging the eyes: fingers to the temples, the head bowed (held for the cast time)
	dur = 0.3,
	loop = true,
	joints = {
		RightShoulder = hold(150, 0, 34),
		LeftShoulder = hold(150, 0, -34),
		RightElbow = hold(135),
		LeftElbow = hold(135),
		Waist = hold(6),
		Neck = hold(-16),
	},
}
C.flinch = { -- hit: knocked back a little
	dur = 0.34,
	joints = {
		Waist = { K(0, 0), K(0.06, 22), K(0.34, 0) },
		Neck = { K(0, 0), K(0.06, 22), K(0.34, 0) },
		RightShoulder = { K(0, 0, 0, 0), K(0.06, -20, 0, 34), K(0.34, 0, 0, 0) },
		LeftShoulder = { K(0, 0, 0, 0), K(0.06, -20, 0, -34), K(0.34, 0, 0, 0) },
	},
}

-- Weapons. One-handed slashes: high right to low left, backhand, then overhead.
C.slash = {
	dur = 0.32,
	joints = {
		RightShoulder = { K(0, 150, 0, 44), K(0.1, 60, 0, -24), K(0.2, 44, 0, -30), K(0.32, 60, 0, 20) },
		RightElbow = { K(0, 40), K(0.1, 4), K(0.32, 30) },
		LeftShoulder = hold(40, 0, -20),
		LeftElbow = hold(70),
		Waist = { K(0, 0, 30), K(0.1, -6, -30), K(0.32, 0, 0) },
	},
}
C.backslash = {
	dur = 0.32,
	joints = {
		RightShoulder = { K(0, 60, 0, -30), K(0.1, 100, 0, 70), K(0.2, 96, 0, 74), K(0.32, 60, 0, 20) },
		RightElbow = { K(0, 60), K(0.1, 4), K(0.32, 30) },
		LeftShoulder = hold(40, 0, -20),
		LeftElbow = hold(70),
		Waist = { K(0, 0, -26), K(0.1, -6, 30), K(0.32, 0, 0) },
	},
}
C.overhead = {
	dur = 0.4,
	joints = {
		RightShoulder = { K(0, 175, 0, 6), K(0.14, 178, 0, 6), K(0.24, 50, 0, 4), K(0.4, 50, 0, 16) },
		RightElbow = { K(0, 30), K(0.24, 0), K(0.4, 30) },
		LeftShoulder = hold(40, 0, -20),
		LeftElbow = hold(70),
		Waist = { K(0, 12), K(0.14, 14), K(0.24, -30), K(0.4, 0) },
	},
}
-- two-handed: both hands on the hilt, wide and slow
C.heavy = {
	dur = 0.55,
	joints = {
		RightShoulder = { K(0, 120, 0, 50), K(0.22, 120, 0, 52), K(0.34, 60, 0, -30), K(0.55, 50, 0, 10) },
		LeftShoulder = { K(0, 120, 0, 30), K(0.22, 120, 0, 32), K(0.34, 60, 0, -46), K(0.55, 50, 0, -10) },
		RightElbow = { K(0, 30), K(0.34, 4), K(0.55, 30) },
		LeftElbow = { K(0, 50), K(0.34, 10), K(0.55, 40) },
		Waist = { K(0, 4, 50), K(0.22, 4, 54), K(0.34, -10, -50), K(0.55, 0, 0) },
	},
}
C.heavyOver = {
	dur = 0.62,
	joints = {
		RightShoulder = { K(0, 176, 0, 4), K(0.28, 178, 0, 4), K(0.4, 40, 0, 4), K(0.62, 40, 0, 10) },
		LeftShoulder = { K(0, 176, 0, -4), K(0.28, 178, 0, -4), K(0.4, 40, 0, -4), K(0.62, 40, 0, -10) },
		RightElbow = { K(0, 30), K(0.4, 0), K(0.62, 30) },
		LeftElbow = { K(0, 30), K(0.4, 0), K(0.62, 30) },
		Waist = { K(0, 16), K(0.28, 18), K(0.4, -40), K(0.62, 0) },
		Neck = { K(0, 14), K(0.4, -10), K(0.62, 0) },
	},
}
C.thrust = { -- spears and staffs: a long poke
	dur = 0.36,
	joints = {
		RightShoulder = { K(0, 40, 0, 20), K(0.1, 92, 0, 0), K(0.2, 90, 0, 0), K(0.36, 40, 0, 16) },
		LeftShoulder = { K(0, 60, 0, 20), K(0.1, 86, 0, 10), K(0.36, 60, 0, 14) },
		RightElbow = { K(0, 100), K(0.1, 0), K(0.36, 80) },
		LeftElbow = { K(0, 60), K(0.1, 20), K(0.36, 60) },
		Waist = { K(0, 0, 20), K(0.1, -14, -10), K(0.36, 0, 0) },
	},
}
C.spin = { -- whirlwinds, spinning cleaves, spin volleys: the whole body turns once
	dur = 0.5,
	joints = {
		Root = { K(0, 0, 0), K(0.25, 0, 180), K(0.5, 0, 360) },
		RightShoulder = hold(10, 0, 88),
		LeftShoulder = hold(10, 0, -88),
		RightElbow = hold(4),
		LeftElbow = hold(4),
	},
}
C.bash = { -- the shield arm drives forward
	dur = 0.36,
	joints = {
		LeftShoulder = { K(0, 60, 0, -20), K(0.1, 88, 0, 10), K(0.22, 86, 0, 10), K(0.36, 60, 0, -14) },
		LeftElbow = { K(0, 90), K(0.1, 40), K(0.36, 80) },
		Waist = { K(0, 0, -16), K(0.1, -10, 22), K(0.36, 0, 0) },
		RightShoulder = hold(20, 0, 20),
	},
}
C.block = { -- shield or guard up, held
	dur = 0.8,
	joints = {
		LeftShoulder = { K(0, 30, 0, -10), K(0.1, 84, 0, 16), K(0.65, 84, 0, 16), K(0.8, 30, 0, -10) },
		LeftElbow = { K(0, 60), K(0.1, 80), K(0.8, 60) },
		RightShoulder = { K(0, 20, 0, 10), K(0.1, 60, 0, -10), K(0.65, 60, 0, -10), K(0.8, 20, 0, 10) },
		RightElbow = { K(0, 30), K(0.1, 100), K(0.8, 30) },
		Waist = { K(0, 0), K(0.1, -10), K(0.8, 0) },
	},
}
C.shoot = { -- pistols, rifles and cannons: aim with both hands and kick back
	dur = 0.3,
	joints = {
		RightShoulder = { K(0, 86, 0, 0), K(0.04, 98, 0, 0), K(0.3, 88, 0, 0) },
		RightElbow = hold(2),
		LeftShoulder = hold(80, 0, 30),
		LeftElbow = hold(40),
		Waist = hold(0, -14),
		Neck = hold(0, 8),
	},
}
C.bow = { -- draw and loose
	dur = 0.45,
	joints = {
		LeftShoulder = hold(90, 0, -6),
		LeftElbow = hold(2),
		RightShoulder = { K(0, 90, 0, 0), K(0.3, 90, 0, -16), K(0.36, 90, 0, 20), K(0.45, 80, 0, 10) },
		RightElbow = { K(0, 10), K(0.3, 140), K(0.36, 20), K(0.45, 30) },
		Waist = hold(0, 50),
		Neck = hold(0, -46),
	},
}
C.throw = { -- stars, boomerangs, thrown axes and shields
	dur = 0.36,
	joints = {
		RightShoulder = { K(0, 170, 0, 30), K(0.12, 60, 0, 0), K(0.24, 40, 0, -10), K(0.36, 30, 0, 14) },
		RightElbow = { K(0, 70), K(0.12, 4), K(0.36, 30) },
		LeftShoulder = hold(60, 0, -30),
		Waist = { K(0, 4, 30), K(0.12, -10, -24), K(0.36, 0, 0) },
	},
}
C.lash = { -- whips, rope darts, yo-yos: a wide fling from the shoulder
	dur = 0.42,
	joints = {
		RightShoulder = { K(0, 160, 0, 60), K(0.16, 150, 0, 70), K(0.28, 70, 0, -20), K(0.42, 40, 0, 14) },
		RightElbow = { K(0, 80), K(0.16, 90), K(0.28, 0), K(0.42, 30) },
		RightWrist = { K(0, 0), K(0.28, -40), K(0.42, 0) },
		LeftShoulder = hold(30, 0, -30),
		Waist = { K(0, 4, 36), K(0.28, -6, -30), K(0.42, 0, 0) },
	},
}

-- Weapon holds (2026-11-18, the weapon meshes): while the weapon is held (key 2) and the hero stands, runs or
-- jumps with no action playing, the arms take the weapon's ready stance over the Animator's arm swing (the legs
-- keep walking). Each weapon's meshes (art/blender/weapons.py, Config.WeaponArt) are posed for its stance and
-- its swings: blades held up and forward, blasters and spears along the arm so they aim where the arm points,
-- shields on the back of the forearm so they face forward with the forearm raised, the bow upright with the
-- arm out. tests/weapon_art_test.luau poses the rig and checks every weapon clears the ground and the head.
C.holdFists = { -- a boxer's guard
	dur = 1,
	loop = true,
	joints = {
		RightShoulder = hold(52, 0, -14),
		RightElbow = hold(100),
		LeftShoulder = hold(60, 0, 14),
		LeftElbow = hold(108),
	},
}
C.holdOne = { -- the blade up and forward, the free hand relaxed
	dur = 1,
	loop = true,
	joints = {
		RightShoulder = hold(14, 0, 6),
		RightElbow = hold(48),
		LeftShoulder = hold(10, 0, -8),
		LeftElbow = hold(28),
	},
}
C.holdTwo = { -- both hands forward on the hilt, the blade raised
	dur = 1,
	loop = true,
	joints = {
		RightShoulder = hold(30, 0, -16),
		RightElbow = hold(46),
		LeftShoulder = hold(36, 0, 22),
		LeftElbow = hold(50),
	},
}
C.holdDual = { -- a blade in each hand, both up and forward
	dur = 1,
	loop = true,
	joints = {
		RightShoulder = hold(14, 0, 8),
		RightElbow = hold(48),
		LeftShoulder = hold(14, 0, -8),
		LeftElbow = hold(48),
	},
}
C.holdShield = { -- the shield arm up in front of the chest (the shield faces forward), the sword arm ready
	dur = 1,
	loop = true,
	joints = {
		LeftShoulder = hold(35, 0, 20),
		LeftElbow = hold(125),
		RightShoulder = hold(14, 0, 6),
		RightElbow = hold(48),
	},
}
C.holdRanged = { -- low ready: the blaster forward and a little down
	dur = 1,
	loop = true,
	joints = {
		RightShoulder = hold(30, 0, -6),
		RightElbow = hold(34),
		LeftShoulder = hold(10, 0, -6),
		LeftElbow = hold(20),
	},
}
C.holdLong = { -- rifles and crossbows: low ready, the other hand forward under the barrel
	dur = 1,
	loop = true,
	joints = {
		RightShoulder = hold(30, 0, -10),
		RightElbow = hold(34),
		LeftShoulder = hold(40, 0, 26),
		LeftElbow = hold(50),
	},
}
C.holdTwin = { -- a blaster in each hand at low ready
	dur = 1,
	loop = true,
	joints = {
		RightShoulder = hold(30, 0, -6),
		RightElbow = hold(34),
		LeftShoulder = hold(30, 0, 6),
		LeftElbow = hold(34),
	},
}
C.holdBow = { -- the bow upright in the left hand, a little forward
	dur = 1,
	loop = true,
	joints = {
		LeftShoulder = hold(40, 0, -8),
		LeftElbow = hold(30),
		RightShoulder = hold(10, 0, 6),
		RightElbow = hold(20),
	},
}
C.holdPole = { -- spears and staffs levelled forward, the left hand back along the shaft
	dur = 1,
	loop = true,
	joints = {
		RightShoulder = hold(26, 0, 0),
		RightElbow = hold(64),
		LeftShoulder = hold(36, 0, 26),
		LeftElbow = hold(54),
	},
}
C.holdExotic = { -- whips, yo-yos and rope darts hang from the hand, held out a little
	dur = 1,
	loop = true,
	joints = {
		RightShoulder = hold(16, 0, 8),
		RightElbow = hold(40),
		LeftShoulder = hold(10, 0, -8),
		LeftElbow = hold(28),
	},
}

-- the left hand's versions
C.punchL = HeroAnim.mirror(C.punch)
C.blastL = HeroAnim.mirror(C.blast)
C.slashL = HeroAnim.mirror(C.slash)

-- The power paths' signature casts (nate's playtest 2026-11-18: "animations for all attacks/powers... my character
-- should have an animation"). Every one moves the whole body: a set stance (hips and knees), an anticipation
-- before the release, the release itself, then a follow-through. HeroAnim.castClip picks them by path and shape.
C.palmPush = { -- Pulse, Tide: both palms driven forward from the hip
	dur = 0.55,
	joints = {
		RightShoulder = {
			K(0, 10, 0, 30),
			K(0.14, -10, 0, 40),
			K(0.24, 90, 0, 8),
			K(0.42, 88, 0, 8),
			K(0.55, 30, 0, 20),
		},
		LeftShoulder = {
			K(0, 10, 0, -30),
			K(0.14, -10, 0, -40),
			K(0.24, 90, 0, -8),
			K(0.42, 88, 0, -8),
			K(0.55, 30, 0, -20),
		},
		RightElbow = { K(0, 60), K(0.14, 110), K(0.24, 0), K(0.55, 30) },
		LeftElbow = { K(0, 60), K(0.14, 110), K(0.24, 0), K(0.55, 30) },
		RightWrist = { K(0, 0), K(0.24, 70), K(0.55, 0) },
		LeftWrist = { K(0, 0), K(0.24, 70), K(0.55, 0) },
		Waist = { K(0, 0), K(0.14, 14), K(0.24, -16), K(0.55, 0) },
		RightHip = { K(0, 0), K(0.24, -24), K(0.55, 0) },
		LeftHip = { K(0, 0), K(0.24, 34), K(0.55, 0) },
		LeftKnee = { K(0, 0), K(0.24, -30), K(0.55, 0) },
		RightKnee = { K(0, 0), K(0.24, -16), K(0.55, 0) },
		Root = { K(0, 0, 0, 0, 0), K(0.24, 0, 0, 0, -0.35), K(0.55, 0, 0, 0, 0) },
	},
}
C.hurl = { -- Fire, Volt, Gadgeteer: a pitcher's wind-up and throw, the off arm pointing at the target
	dur = 0.55,
	joints = {
		RightShoulder = { K(0, 0, 0, 20), K(0.16, 160, 0, 40), K(0.28, 70, 0, 4), K(0.55, 20, 0, 16) },
		RightElbow = { K(0, 30), K(0.16, 90), K(0.28, 0), K(0.55, 30) },
		LeftShoulder = { K(0, 20, 0, -10), K(0.16, 88, 0, -6), K(0.28, 30, 0, -30), K(0.55, 10, 0, -14) },
		Waist = { K(0, 0), K(0.16, 10, 36), K(0.28, -18, -30), K(0.55, 0, 0) },
		Neck = { K(0, 0), K(0.16, 0, -30), K(0.28, 0, 20), K(0.55, 0, 0) },
		LeftHip = { K(0, 0), K(0.16, 50), K(0.28, 30), K(0.55, 0) },
		LeftKnee = { K(0, 0), K(0.16, -60), K(0.28, -20), K(0.55, 0) },
		RightHip = { K(0, 0), K(0.28, -30), K(0.55, 0) },
		Root = { K(0, 0, 0, 0, 0), K(0.28, 0, 0, 0, -0.3), K(0.55, 0, 0, 0, 0) },
	},
}
C.stomp = { -- Earth, Titan, Colossus: knee up high, then the foot and both fists come down together
	dur = 0.6,
	joints = {
		RightHip = { K(0, 0), K(0.2, 100, 0, 10), K(0.32, 10, 0, 14), K(0.6, 0) },
		RightKnee = { K(0, 0), K(0.2, -100), K(0.32, -10), K(0.6, 0) },
		LeftKnee = { K(0, 0), K(0.2, -10), K(0.32, -50), K(0.6, 0) },
		LeftHip = { K(0, 0), K(0.32, 40), K(0.6, 0) },
		RightShoulder = { K(0, 20, 0, 20), K(0.2, 150, 0, 30), K(0.32, -10, 0, 40), K(0.6, 10, 0, 20) },
		LeftShoulder = { K(0, 20, 0, -20), K(0.2, 150, 0, -30), K(0.32, -10, 0, -40), K(0.6, 10, 0, -20) },
		RightElbow = { K(0, 40), K(0.2, 60), K(0.32, 10), K(0.6, 30) },
		LeftElbow = { K(0, 40), K(0.2, 60), K(0.32, 10), K(0.6, 30) },
		Waist = { K(0, 0), K(0.2, 16), K(0.32, -30), K(0.6, 0) },
		Root = { K(0, 0, 0, 0, 0), K(0.2, 0, 0, 0, 0.4), K(0.32, 0, 0, 0, -0.8), K(0.6, 0, 0, 0, 0) },
	},
}
C.sweep = { -- Frost, Spirit: a wide arm sweep from one side to the other, turning the whole body
	dur = 0.6,
	joints = {
		RightShoulder = { K(0, 30, 0, 20), K(0.16, 70, 0, 90), K(0.4, 80, 0, -10), K(0.6, 20, 0, 20) },
		RightElbow = { K(0, 60), K(0.16, 10), K(0.4, 10), K(0.6, 40) },
		LeftShoulder = { K(0, 20, 0, -20), K(0.16, 40, 0, -10), K(0.4, 60, 0, -80), K(0.6, 10, 0, -20) },
		LeftElbow = { K(0, 40), K(0.4, 10), K(0.6, 40) },
		Waist = { K(0, 0), K(0.16, 0, -40), K(0.4, -8, 40), K(0.6, 0, 0) },
		Neck = { K(0, 0), K(0.16, 0, 20), K(0.4, 0, -20), K(0.6, 0, 0) },
		RightHip = { K(0, 0), K(0.4, -20, 0, 14), K(0.6, 0) },
		LeftHip = { K(0, 0), K(0.4, 26, 0, -14), K(0.6, 0) },
		LeftKnee = { K(0, 0), K(0.4, -34), K(0.6, 0) },
		Root = { K(0, 0, 0, 0, 0), K(0.4, 0, 0, 0, -0.4), K(0.6, 0, 0, 0, 0) },
	},
}
C.quickDraw = { -- Gunslinger: the hand snaps to the hip, up and fires, with a recoil kick and a step back
	dur = 0.45,
	joints = {
		RightShoulder = {
			K(0, 0, 0, 10),
			K(0.08, -10, 0, 20),
			K(0.16, 92, 0, 0),
			K(0.24, 110, 0, 0),
			K(0.45, 40, 0, 12),
		},
		RightElbow = { K(0, 30), K(0.08, 90), K(0.16, 0), K(0.24, 20), K(0.45, 40) },
		LeftShoulder = { K(0, 20), K(0.16, 84, 0, 10), K(0.45, 20) },
		LeftElbow = { K(0, 60), K(0.16, 40), K(0.45, 60) },
		Waist = { K(0, 0), K(0.16, 0, -30), K(0.24, 10, -30), K(0.45, 0, 0) },
		Neck = { K(0, 0), K(0.16, 0, 26), K(0.45, 0, 0) },
		RightHip = { K(0, 0), K(0.16, -26), K(0.45, 0) },
		LeftHip = { K(0, 0), K(0.16, 20), K(0.45, 0) },
		LeftKnee = { K(0, 0), K(0.16, -24), K(0.45, 0) },
	},
}
C.vanish = { -- Shadow: a low crouch, the cloak arm across the face, then a spring up and out
	dur = 0.6,
	joints = {
		RightShoulder = { K(0, 20), K(0.2, 100, 0, -40), K(0.4, 60, 0, 60), K(0.6, 20, 0, 20) },
		RightElbow = { K(0, 40), K(0.2, 120), K(0.4, 10), K(0.6, 40) },
		LeftShoulder = { K(0, 20), K(0.2, -30, 0, -30), K(0.4, 40, 0, -70), K(0.6, 20, 0, -20) },
		Waist = { K(0, 0), K(0.2, -30), K(0.4, 6), K(0.6, 0) },
		Neck = { K(0, 0), K(0.2, -14), K(0.6, 0) },
		RightHip = { K(0, 0), K(0.2, 60), K(0.4, 10), K(0.6, 0) },
		LeftHip = { K(0, 0), K(0.2, 40), K(0.4, -10), K(0.6, 0) },
		RightKnee = { K(0, 0), K(0.2, -90), K(0.4, -10), K(0.6, 0) },
		LeftKnee = { K(0, 0), K(0.2, -80), K(0.4, -10), K(0.6, 0) },
		Root = { K(0, 0, 0, 0, 0), K(0.2, 0, 0, 0, -1.1), K(0.4, 0, 0, 0, 0.2), K(0.6, 0, 0, 0, 0) },
	},
}
C.combo3 = { -- Martial: jab, cross, and a spinning back kick
	dur = 0.75,
	joints = {
		LeftShoulder = { K(0, 50, 0, -10), K(0.08, 92, 0, -4), K(0.16, 50, 0, -10), K(0.75, 40, 0, -14) },
		LeftElbow = { K(0, 100), K(0.08, 4), K(0.16, 100), K(0.75, 90) },
		RightShoulder = {
			K(0, 50, 0, 10),
			K(0.16, 50, 0, 10),
			K(0.24, 92, 0, 4),
			K(0.34, 40, 0, 30),
			K(0.75, 30, 0, 20),
		},
		RightElbow = { K(0, 100), K(0.24, 4), K(0.34, 90), K(0.75, 90) },
		Waist = { K(0, 0, 10), K(0.08, 0, 20), K(0.24, -6, -26), K(0.4, 0, 60), K(0.75, 0, 0) },
		RightHip = { K(0, 0), K(0.4, 20), K(0.52, 90, 0, 30), K(0.62, 80, 0, 30), K(0.75, 0) },
		RightKnee = { K(0, 0), K(0.4, -60), K(0.52, -4), K(0.75, 0) },
		LeftKnee = { K(0, -10), K(0.52, -24), K(0.75, 0) },
		Root = { K(0, 0, 0, 0, 0), K(0.34, 0, 0, 0, 0), K(0.62, 0, -180, 0, 0), K(0.75, 0, -360, 0, 0) },
	},
}
C.charge2 = { -- Juggernaut: the shoulder dropped, a heavy run-in step and a ram
	dur = 0.55,
	joints = {
		Waist = { K(0, 0), K(0.16, -34, 20), K(0.34, -30, 30), K(0.55, 0, 0) },
		RightShoulder = { K(0, 20, 0, 10), K(0.16, 40, 0, 50), K(0.34, 60, 0, 70), K(0.55, 20, 0, 20) },
		RightElbow = { K(0, 60), K(0.16, 100), K(0.55, 60) },
		LeftShoulder = { K(0, 20, 0, -10), K(0.16, -30, 0, -20), K(0.55, 10, 0, -14) },
		LeftElbow = hold(90),
		RightHip = { K(0, 0), K(0.16, 50), K(0.34, -30), K(0.55, 0) },
		LeftHip = { K(0, 0), K(0.16, -30), K(0.34, 50), K(0.55, 0) },
		RightKnee = { K(0, 0), K(0.16, -50), K(0.34, -10), K(0.55, 0) },
		LeftKnee = { K(0, 0), K(0.16, -10), K(0.34, -60), K(0.55, 0) },
		Root = { K(0, 0, 0, 0, 0), K(0.16, 0, 0, 0, -0.4), K(0.55, 0, 0, 0, 0) },
	},
}
C.temple = { -- Mind: two fingers to the temple, then the other hand thrust out at the target
	dur = 0.65,
	joints = {
		RightShoulder = { K(0, 20, 0, 20), K(0.18, 120, 0, 60), K(0.65, 30, 0, 20) },
		RightElbow = { K(0, 40), K(0.18, 140), K(0.5, 140), K(0.65, 40) },
		LeftShoulder = {
			K(0, 20, 0, -20),
			K(0.18, 30, 0, -30),
			K(0.3, 92, 0, -4),
			K(0.52, 92, 0, -4),
			K(0.65, 20, 0, -20),
		},
		LeftElbow = { K(0, 40), K(0.18, 90), K(0.3, 0), K(0.65, 40) },
		LeftWrist = { K(0, 0), K(0.3, 60), K(0.65, 0) },
		Waist = { K(0, 0), K(0.18, 10, -10), K(0.3, -6, 20), K(0.65, 0, 0) },
		Neck = { K(0, 0), K(0.18, -20), K(0.3, 10), K(0.65, 0) },
		LeftHip = { K(0, 0), K(0.3, 24), K(0.65, 0) },
		LeftKnee = { K(0, 0), K(0.3, -20), K(0.65, 0) },
	},
}
C.raise =
	{ -- Light, Spirit's supers and every Mystic buff: arms rise overhead, the chest lifts, up on the toes
		dur = 0.75,
		joints = {
			RightShoulder = {
				K(0, 10, 0, 20),
				K(0.25, 70, 0, 60),
				K(0.45, 170, 0, 20),
				K(0.62, 170, 0, 20),
				K(0.75, 20, 0, 20),
			},
			LeftShoulder = {
				K(0, 10, 0, -20),
				K(0.25, 70, 0, -60),
				K(0.45, 170, 0, -20),
				K(0.62, 170, 0, -20),
				K(0.75, 20, 0, -20),
			},
			RightElbow = { K(0, 30), K(0.45, 10), K(0.75, 30) },
			LeftElbow = { K(0, 30), K(0.45, 10), K(0.75, 30) },
			Waist = { K(0, 0), K(0.25, -10), K(0.45, 18), K(0.75, 0) },
			Neck = { K(0, 0), K(0.45, 26), K(0.75, 0) },
			RightHip = { K(0, 0), K(0.25, 20), K(0.45, -6), K(0.75, 0) },
			LeftHip = { K(0, 0), K(0.25, 20), K(0.45, -6), K(0.75, 0) },
			RightKnee = { K(0, 0), K(0.25, -40), K(0.45, 0), K(0.75, 0) },
			LeftKnee = { K(0, 0), K(0.25, -40), K(0.45, 0), K(0.75, 0) },
			Root = {
				K(0, 0, 0, 0, 0),
				K(0.25, 0, 0, 0, -0.4),
				K(0.45, 0, 0, 0, 0.5),
				K(0.62, 0, 0, 0, 0.5),
				K(0.75, 0, 0, 0, 0),
			},
		},
	}
C.ground = { -- Earth, Tide and Colossus areas: a crouch, both palms slapped to the ground
	dur = 0.6,
	joints = {
		RightShoulder = { K(0, 20, 0, 20), K(0.2, 150, 0, 20), K(0.34, 60, 0, 30), K(0.6, 20, 0, 20) },
		LeftShoulder = { K(0, 20, 0, -20), K(0.2, 150, 0, -20), K(0.34, 60, 0, -30), K(0.6, 20, 0, -20) },
		RightElbow = { K(0, 30), K(0.34, 0), K(0.6, 30) },
		LeftElbow = { K(0, 30), K(0.34, 0), K(0.6, 30) },
		Waist = { K(0, 0), K(0.2, 10), K(0.34, -50), K(0.6, 0) },
		RightHip = { K(0, 0), K(0.34, 70), K(0.6, 0) },
		LeftHip = { K(0, 0), K(0.34, 20, 0, -20), K(0.6, 0) },
		RightKnee = { K(0, 0), K(0.34, -100), K(0.6, 0) },
		LeftKnee = { K(0, 0), K(0.34, -60), K(0.6, 0) },
		Root = { K(0, 0, 0, 0, 0), K(0.34, 0, 0, 0, -1.3), K(0.6, 0, 0, 0, 0) },
	},
}

-- The standing brace under any cast that leaves the legs alone (HeroAnimator adds it only while the hero
-- stands: a running hero's legs stay the Animator's): feet set apart, knees soft, a small dip
C.brace = {
	dur = 1,
	loop = true,
	joints = {
		RightHip = hold(-16, 0, 8),
		LeftHip = hold(22, 0, -8),
		RightKnee = hold(-14),
		LeftKnee = hold(-26),
		Root = hold(0, 0, 0, -0.3),
	},
}

-- The animation pass's clips (Shared.HeroMoves): every power's own move, every weapon's combo and skills, the
-- mobility poses and transitions, block, carry, revive, gadgets, interact, Awakening and the hit reactions
local HeroMoves = if script
	then require((script :: any).Parent.HeroMoves)
	else (require :: any)("./HeroMoves")
for name, clip in HeroMoves.CLIPS do
	assert(C[name] == nil, "HeroMoves clip " .. name .. " is already a HeroAnim clip")
	C[name] = clip
end
-- move-2 (2026-11-19): the climbing, crawling, flipping and sprinting clips (Shared.ClimbAnim)
local ClimbAnim = if script
	then require((script :: any).Parent.ClimbAnim)
	else (require :: any)("./ClimbAnim")
for name, clip in ClimbAnim.CLIPS do
	assert(C[name] == nil, "ClimbAnim clip " .. name .. " is already a HeroAnim clip")
	C[name] = clip
end
-- the feel moves (2026-11-23, EL 879): slide, roll, vault, wall kick, pole swing, dolphin, pound bounce (Shared.FeelAnim)
local FeelAnim = if script then require((script :: any).Parent.FeelAnim) else (require :: any)("./FeelAnim")
for name, clip in FeelAnim.CLIPS do
	assert(C[name] == nil, "FeelAnim clip " .. name .. " is already a HeroAnim clip")
	C[name] = clip
end
-- surfing and the carry (2026-11-23, EL 879): the roof stances, hanging and holding (Shared.RideAnim)
local RideAnim = if script then require((script :: any).Parent.RideAnim) else (require :: any)("./RideAnim")
for name, clip in RideAnim.CLIPS do
	assert(C[name] == nil, "RideAnim clip " .. name .. " is already a HeroAnim clip")
	C[name] = clip
end
-- stealth (2026-11-21): the sneak crouch, the takedowns and the cloak swirl (Shared.StealthAnim)
local StealthAnim = if script
	then require((script :: any).Parent.StealthAnim)
	else (require :: any)("./StealthAnim")
for name, clip in StealthAnim.CLIPS do
	assert(C[name] == nil, "StealthAnim clip " .. name .. " is already a HeroAnim clip")
	C[name] = clip
end
for name, clip in HeroMoves.UPGRADES do
	assert(C[name] ~= nil, "HeroMoves upgrade " .. name .. " is not a HeroAnim clip")
	C[name] = clip
end
for name, legs in HeroMoves.LEGS_FOR do
	if C[name] then
		C[name] = HeroMoves.addLegs(C[name], legs)
	end
end

HeroAnim.CLIPS = C

-- the mode pose for a hero: nil means the Animator's own (ground walk, idle and jump). current: the pose it
-- has now, so hover and fly (and the Downed kneel and crawl) switch with a margin instead of flickering.
-- ctx (the animation pass, optional): vy the vertical speed (a steep fall in flight dives), giveUp (the Downed
-- hero gave up), ride (the hero's power path, for its travel power's own ride pose).
-- back: the share of the speed going backwards relative to where the body faces (0..1; flyBack past backShare)
export type ModeCtx = { vy: number?, giveUp: boolean?, ride: string?, back: number?, side: number? }
HeroAnim.backShare = 0.55
HeroAnim.sideShare = 0.6 -- side: the share of the speed to the body's right (+) or left (-), the side-step past this
HeroAnim.sprintSpeed = 44 -- running faster than this (Super-speed) leans into the sprint
HeroAnim.runFastSpeed = ClimbAnim.runFastSpeed -- everyone's sprint stride past this (move-2)
HeroAnim.wallSprintVy = 30 -- going up a wall faster than this is Super-speed's run up it, not a climb
HeroAnim.flyFastSpeed = 95 -- flying faster than this (a boost) locks into the boost pose
HeroAnim.diveShare = 0.75 -- falling faster than this share of the flight speed (and over 40) dives

-- the travel powers' ride poses by path (Tide keeps the surf stance)
HeroAnim.RIDE_CLIPS = {
	Fire = "rideJet",
	Earth = "rideRock",
	Tide = "ride",
	Gadgeteer = "rideBoard",
	Mind = "ridePlatform",
	Spirit = "rideSoul", -- Out of Body (Soul, the rework 2026-11-21): the freed soul flies loose
	Light = "rideRail",
} :: { [string]: string }

function HeroAnim.modeClip(
	mode: string?,
	speed: number,
	downed: boolean,
	current: string?,
	ctx: ModeCtx?
): string?
	if downed then
		if ctx and ctx.giveUp then
			return "giveUp"
		end
		local still = if current == "downedMove" then speed < 1.5 else speed < 3
		return if still then "downed" else "downedMove"
	end
	if mode == nil or mode == "ground" then
		-- omnidirectional on foot (Config.Move.omni.ground): backpedal and side-step at any pace, never turned round
		if speed > 3 then
			local back = ctx and ctx.back or 0
			local backAt = if current == "runBack" then HeroAnim.backShare - 0.15 else HeroAnim.backShare
			if back >= backAt then
				return "runBack"
			end
			local side = ctx and ctx.side or 0
			local stepping = current == "strafeR" or current == "strafeL"
			local sideAt = if stepping then HeroAnim.sideShare - 0.15 else HeroAnim.sideShare
			if math.abs(side) >= sideAt then
				return if side > 0 then "strafeR" else "strafeL"
			end
		end
		local fast = if current == "sprint" then HeroAnim.sprintSpeed - 6 else HeroAnim.sprintSpeed
		if speed > fast then
			return "sprint"
		end
		-- everyone's sprint on Boost (move-2): the harder stride (ClimbAnim.runFast)
		local jog = if current == "runFast" then HeroAnim.runFastSpeed - 2 else HeroAnim.runFastSpeed
		return if speed > jog then "runFast" else nil
	end
	if mode == "fly" then
		local vy = ctx and ctx.vy or 0
		if vy < -40 and -vy > speed * HeroAnim.diveShare then
			return "dive"
		end
		local limit = if current == "hover" then HeroAnim.hoverSpeed + 4 else HeroAnim.hoverSpeed - 4
		if speed < limit then
			return "hover"
		end
		local back = ctx and ctx.back or 0
		local backAt = if current == "flyBack" then HeroAnim.backShare - 0.15 else HeroAnim.backShare
		if back >= backAt then
			return "flyBack" -- backwards (a boost too): lean back, never the forward dive pose
		end
		local boost = if current == "flyFast" then HeroAnim.flyFastSpeed - 10 else HeroAnim.flyFastSpeed
		if speed > boost then
			return "flyFast"
		end
		return "fly"
	end
	if mode == "barrelRoll" then
		-- the roll's way from the body's sideways travel (other devices read only the mode)
		return if (ctx and ctx.side or 0) < 0 then "barrelRollL" else "barrelRoll"
	end
	if mode == "charge" then
		return "leapCrouch" -- the Leap crouch (the old "charge" clip was a shoulder barge)
	elseif mode == "water" then
		return "waterRun" -- Super-speed across the water (swimming is "swim")
	elseif mode == "ride" then
		return ctx and ctx.ride and HeroAnim.RIDE_CLIPS[ctx.ride] or "ride"
	elseif mode == "climb" and math.abs(ctx and ctx.vy or 0) > 2 then
		return "wall" -- Leaping crawling over the face on its grab (2026-12-16): the climbing stroke, not the hang
	elseif mode == "wall" and (ctx and ctx.vy or 0) > HeroAnim.wallSprintVy then
		return "wallSprint" -- Super-speed running up a wall (2026-12-16; the climbing pose was a crawl)
	end
	if C[mode] then
		return mode
	end
	return "air"
end

-- The one-shot a mode change plays (every device: it comes from the mode). fall: the hero's downward speed
-- just before (studs a second), flat its sideways speed; nil when the change needs none.
HeroAnim.landSpeed = 22 -- a landing faster than this bends the knees
HeroAnim.landHardSpeed = 70 -- and this fast is the superhero landing (EmoteFx's big landing too)
HeroAnim.rollSpeed = 40 -- landing this fast on the move rolls through it
local AIRBORNE: { [string]: boolean } = {
	air = true,
	glide = true,
	fly = true,
	swing = true,
	dash = true,
	arc = true,
	ride = true,
	flip = true,
	climbVault = true,
	bound = true,
	barrelRoll = true,
}
-- the feel moves in the air (Shared.FeelAnim)
for name in RideAnim.AIRBORNE do
	AIRBORNE[name] = true
end
for name in FeelAnim.AIRBORNE do
	AIRBORNE[name] = true
end
function HeroAnim.transition(from: string?, to: string?, fall: number, flat: number): string?
	from, to = from or "ground", to or "ground"
	if from == to then
		return nil
	end
	if to == "fly" then
		return if from == "ground" or from == "charge" or from == "swim" then "takeoff" else nil
	elseif to == "glide" then
		return "glideOpen"
	elseif to == "swing" then
		return "swingCatch"
	elseif to == "dash" then
		return "dashStart"
	elseif to == "wall" or to == "wallrun" then
		return "wallGrab"
	elseif to == "climb" then
		return if from == "bound" then "leapRegrab" else "leapGrab" -- the Hulk grab (move-2)
	elseif to == "crawl" then
		return "crawlLand"
	end
	if to == "air" then
		if from == "charge" then
			return "leapOff"
		elseif from == "fly" then
			return "flyStop"
		elseif
			from == "wall"
			or from == "wallrun"
			or from == "climb"
			or from == "bound"
			or from == "crawl"
		then
			return "wallKick"
		elseif from == "swing" then
			return "swingRelease"
		end
		return nil
	end
	if to == "ground" then
		if from == "pound" then
			return "poundLand"
		end
		if not AIRBORNE[from] then
			return nil
		end
		if fall >= HeroAnim.landHardSpeed then
			return "landHard"
		elseif flat >= HeroAnim.rollSpeed and fall >= HeroAnim.landSpeed then
			return "landRoll"
		elseif fall >= HeroAnim.landSpeed then
			return "land"
		end
	end
	return nil
end
HeroAnim.jumpKick = 25 -- the vertical speed jumping up this much in a frame mid-air is an air jump (a flip)

local HOLD_CLIPS = { -- per weapon family: the M1 combo, then what its skills use by shape
	fists = { combo = { "punch", "punchL", "kick" } },
	one = { combo = { "slash", "backslash", "overhead" } },
	two = { combo = { "heavy", "heavy", "heavyOver" } },
	dual = { combo = { "slash", "slashL", "spin" } },
	shield = { combo = { "slash", "bash", "overhead" } },
	ranged = { combo = { "shoot", "shoot", "shoot" } },
	exotic = { combo = { "lash", "lash", "lash" } },
}
HeroAnim.HOLD_CLIPS = HOLD_CLIPS

-- spears and staffs thrust, bows draw, stars and boomerangs are thrown (by weapon id)
local WEAPON_CLIPS: { [number]: { string } } = {
	[14] = { "thrust", "thrust", "heavyOver" }, -- Spear
	[16] = { "thrust", "spin", "heavyOver" }, -- Bo Staff
	[28] = { "bow", "bow", "bow" }, -- Bow
	[29] = { "shoot", "shoot", "shoot" }, -- Crossbow
	[31] = { "throw", "throw", "throw" }, -- Throwing Stars
	[33] = { "slash", "backslash", "spin" }, -- War Fan
	[36] = { "throw", "throw", "throw" }, -- Boomerang
}
HeroAnim.WEAPON_CLIPS = WEAPON_CLIPS

-- the held weapon's ready stance: by family, with the weapons that stand their own way (by weapon id)
local HOLD_FAMILY: { [string]: string } = {
	fists = "holdFists",
	one = "holdOne",
	two = "holdTwo",
	dual = "holdDual",
	shield = "holdShield",
	ranged = "holdRanged",
	exotic = "holdExotic",
}
local HOLD_WEAPON: { [number]: string } = {
	[14] = "holdPole", -- Spear
	[16] = "holdPole", -- Bo Staff
	[26] = "holdTwin", -- Twin Blasters
	[27] = "holdLong", -- Blaster Rifle
	[28] = "holdBow", -- Bow
	[29] = "holdLong", -- Crossbow
	[31] = "holdOne", -- Throwing Stars
	[33] = "holdOne", -- War Fan
	[36] = "holdOne", -- Boomerang
	[37] = "holdPole", -- Trident
	[38] = "holdOne", -- Orb Scepter
	[39] = "holdOne", -- Trick Cards
}
HeroAnim.HOLD_FAMILY = HOLD_FAMILY
HeroAnim.HOLD_WEAPON = HOLD_WEAPON

-- the stance clip for a held weapon (nil: none), by its id and family
function HeroAnim.holdClip(weaponId: number?, family: string?): string?
	local own = weaponId and HOLD_WEAPON[weaponId]
	if own then
		return own
	end
	return if family then HOLD_FAMILY[family] else nil
end

-- the mode poses a weapon stance shows over: standing, running and jumping (the Animator's own poses, and
-- the air pose); flying, gliding, swimming, wall runs, rides and the Downed poses keep their own arms
function HeroAnim.holdsIn(modeClip: string?): boolean
	return modeClip == nil or modeClip == "air"
end
-- The upper-body layer (pt-anims, nate's playtest 2026-11-19: "Make sure it works even if player is flying or
-- mid air"): how much of an action's (or a held state's) legs show over a mode pose, and what of its Root.
-- On the ground (nil) the whole body moves (a running hero keeps most of the Animator's stride); sprinting and
-- running on water keep most of the stride too; every travel pose in the air or the water (flight, hover,
-- boost, dive, glide, a jump or fall, a dash, a zip, a swing, a wall, a ride, swimming, the Leap crouch) keeps
-- its own legs, and the Root keeps only an action's turn (no kneel dip, flip or lean against the flight pitch).
-- The Downed poses keep theirs (nothing plays over them but the hit flinch).
local GROUNDED_RUN = { sprint = true, waterRun = true } :: { [string]: boolean }
function HeroAnim.layer(modeClip: string?, flat: number): (number, boolean)
	if modeClip == nil then
		return (if flat > 6 then 0.3 else 1), false
	end
	if GROUNDED_RUN[modeClip] then
		return 0.3, false
	end
	return 0, true
end
-- an action's Root angles under the upper-body layer: only its turn (y) stays
function HeroAnim.upperRoot(a: { number }): { number }
	return { 0, a[2], 0, 0 }
end
HeroAnim.LEGS = {
	RightHip = true,
	LeftHip = true,
	RightKnee = true,
	LeftKnee = true,
	RightAnkle = true,
	LeftAnkle = true,
} :: { [string]: boolean }

HeroAnim.holdBlend = 0.18 -- the stance fades in and out this long (a swap to or from the weapon)
HeroAnim.holdWeight = 0.92 -- and shows this much over the Animator's arm swing (a little sway stays)
-- (Everything Left 199, 2026-11-23: the stances play as tracks) running, a one-handed stance gives a little more of
-- the arm swing back so the run still reads; a weapon held in both hands never sways (the off hand stays exactly on
-- the grip the solve put it on, so nothing under it may move the arms)
HeroAnim.holdWeightRun = 0.8
HeroAnim.holdWeightTwo = 1
HeroAnim.holdRunSpeed = 6 -- studs a second on the flat: running
function HeroAnim.holdWeightFor(weaponId: number?, flat: number): number
	if weaponId and HeroAnim.TWO_HAND_WEAPON[weaponId] then
		return HeroAnim.holdWeightTwo
	end
	return if flat > HeroAnim.holdRunSpeed then HeroAnim.holdWeightRun else HeroAnim.holdWeight
end

-- a power's skill or super by its shape
local SHAPE_CLIPS: { [string]: string } = {
	bolt = "blast",
	line = "blast",
	chain = "blast",
	cone = "blast",
	arc = "punch",
	nova = "nova",
	area = "slam",
	field = "buff",
	buff = "buff",
	summon = "buff",
	place = "buff",
	decoy = "buff",
	dash = "lunge",
	leap = "lunge",
	ride = "buff",
	launch = "uppercut",
	throw = "throw",
	wall = "slam",
	ramp = "slam",
}
HeroAnim.SHAPE_CLIPS = SHAPE_CLIPS

-- Shapes in four groups for the paths' own moves: aimed (at a target), around (an area round the hero),
-- self (a buff, a field, a summon) and move (a dash, a leap)
local SHAPE_GROUP: { [string]: string } = {
	bolt = "aimed",
	line = "aimed",
	chain = "aimed",
	cone = "aimed",
	arc = "aimed",
	throw = "aimed",
	launch = "aimed",
	nova = "around",
	area = "around",
	wall = "around",
	ramp = "around",
	field = "self",
	buff = "self",
	summon = "self",
	place = "self",
	decoy = "self",
	ride = "self",
	dash = "move",
	leap = "move",
}
HeroAnim.SHAPE_GROUP = SHAPE_GROUP

-- Each path's signature moves by shape group (nate's playtest 2026-11-18); "other" covers the rest. Blade keeps
-- its sword swings (castClip below) and weapons their own sets.
local PATH_CLIPS: { [string]: { [string]: string } } = {
	Volt = { aimed = "hurl", around = "nova", self = "raise", move = "lunge" },
	Frost = { aimed = "sweep", around = "ground", self = "raise", move = "lunge" },
	Fire = { aimed = "hurl", around = "nova", self = "raise", move = "lunge" },
	Earth = { aimed = "stomp", around = "ground", self = "raise", move = "charge2" },
	Tide = { aimed = "palmPush", around = "ground", self = "sweep", move = "lunge" },
	-- the Rogue rework (2026-11-21): Marksman, Engineer, Trickster
	Gunslinger = { aimed = "weakSpot", around = "smokeScope", self = "smokeScope", move = "flareRoll" },
	Gadgeteer = { aimed = "hookShot", around = "domeRaise", self = "droneRelease", move = "bridgeStep" },
	Shadow = { aimed = "cardFlick", around = "vanishAct", self = "mirrorSplit", move = "switchSwap" },
	Titan = { aimed = "uppercut", around = "stomp", self = "buff", move = "charge2" },
	Martial = { aimed = "combo3", around = "kick", self = "buff", move = "lunge" },
	Juggernaut = { aimed = "charge2", around = "slam", self = "buff", move = "charge2" },
	Colossus = { aimed = "stomp", around = "ground", self = "buff", move = "charge2" },
	Beast = { aimed = "clawCross", around = "primalRoar", self = "frenzyHowl", move = "pounce" },
	Pulse = { aimed = "pocketCup", around = "riftThrow", self = "zeroDrift", move = "foldSnap" }, -- Space (2026-11-21)
	Mind = { aimed = "temple", around = "nova", self = "raise", move = "lunge" },
	Spirit = { aimed = "soulFlame", around = "reaperSweep", self = "doubleStep", move = "soulExit" }, -- Soul (2026-11-21)
	Light = { aimed = "blast2", around = "raise", self = "raise", move = "lunge" },
	Nature = { aimed = "brambleWhip", around = "pollenBloom", self = "heartwoodVow", move = "petalRise" },
	Time = { aimed = "momentLock", around = "domeSpread", self = "quickenWind", move = "skipBlink" },
	Dark = { aimed = "graspLash", around = "dreadRoar", self = "veilCast", move = "umbraSink" }, -- Dark (2026-11-21)
	Sound = { aimed = "shriekCup", around = "bassStamp", self = "shieldCross", move = "machTuck" }, -- Sound (2026-11-21)
	Morph = { aimed = "graspYank", around = "snareRise", self = "armsSprout", move = "wingBurst" }, -- Morph (2026-11-21)
	Reality = { aimed = "glitchChop", around = "duckSnap", self = "cutoutTada", move = "sketchStep" }, -- Reality (2026-11-21)
	Magnet = { aimed = "repelThrust", around = "ripTear", self = "orbitSweep", move = "plateHop" }, -- Magnetism (2026-11-21)
	Energy = { aimed = "pitchWind", around = "novaRise", self = "sinkOpen", move = "pulseCrouch" }, -- Energy (2026-11-21)
	Gale = { aimed = "frontShove", around = "funnelCall", self = "windBack", move = "jetLean" }, -- Gale (2026-11-23)
	Mimic = { aimed = "echoPalm", around = "bladeSpin", self = "guiseScan", move = "pourDive" }, -- Mimic (2026-11-21)
}
HeroAnim.PATH_CLIPS = PATH_CLIPS

-- Whether a clip moves the legs itself (else HeroAnimator sets the standing brace under it)
function HeroAnim.movesLegs(name: string): boolean
	local clip = C[name]
	return clip ~= nil and (clip.joints.RightHip ~= nil or clip.joints.LeftHip ~= nil)
end

-- The animation pass (nate's playtest 2026-11-19: "Animation for EVERYTHING"): every power has its own move,
-- so no two abilities in a path share one (PATH_CLIPS above stays the fallback for a new row).
local ABILITY_CLIPS: { [string]: string } = {
	-- Volt
	ChainLightning = "forkHurl",
	DashStrike = "boltRide",
	StaticField = "fistDown",
	ArcFlash = "palmFan",
	Overcharge = "powerUp",
	GroundSpark = "groundSwipe",
	ThunderDrop = "thunderDrop",
	-- Frost
	FreezeBeam = "frostChannel",
	IceSlide = "rampCast",
	FrostNova = "ground",
	SnowWall = "wallRaise",
	GlacierArmor = "armorUp",
	Shatter = "grip",
	BlizzardDome = "blizzard",
	-- Titan
	LiftAndThrow = "liftHurl",
	GroundSlam = "stomp",
	ShoulderCharge = "charge2",
	Brace = "braceUp",
	Haymaker = "haymakerWind",
	RallyRoar = "roar",
	MeteorLeap = "meteorLeap",
	-- Space (id Pulse, the rework 2026-11-21)
	Pull = "foldSnap",
	Float = "gateDraw",
	GravityWell = "wormTwist",
	Repulse = "riftThrow",
	Weightless = "zeroDrift",
	Crush = "pocketCup",
	Singularity = "riftTear",
	-- Blade
	FlashStep = "iaiDash",
	CrescentWave = "crescent",
	RisingBlade = "risingCut",
	ThousandCuts = "bladeFlurry",
	ParryStance = "parryStance",
	BladeStorm = "spin",
	HeavenSplitter = "heavenSplit",
	-- Fire
	FlameJets = "jetLift",
	FireWhip = "fireWhip",
	EmberRing = "ringSpin",
	Flashpoint = "flareLob",
	HeatHaze = "hazeWave",
	PhoenixDive = "phoenixDive",
	Sunfall = "sunfall",
	-- Earth
	RockRide = "summonRise",
	StonePillar = "pillarHeave",
	Quicksand = "sinkSwirl",
	MudWave = "earthPush",
	VineSnare = "rootGrab",
	Sandstorm = "dustDevil",
	Overgrowth = "overgrowth",
	-- Tide
	WaveSurf = "sweep",
	BubblePrison = "bubbleCup",
	Riptide = "tideTwist",
	Geyser = "liftPalm",
	HealingRain = "raise",
	TideMirror = "barrierPush",
	Tsunami = "tsunami",
	-- Marksman (id Gunslinger, the Rogue rework 2026-11-21): the conjured rifle's clean two-handed grip
	RecoilJump = "grappleShot",
	Ricochet = "bankShot",
	TrickShot = "pierceShot",
	BulletTime = "smokeScope",
	GrenadeRoll = "flareRoll",
	DeadeyeMark = "weakSpot",
	HighNoon = "railbreaker",
	-- Engineer (id Gadgeteer)
	Hoverboard = "bridgeStep",
	TurretDrop = "sentryBuild",
	GrappleYank = "hookShot",
	ShockMines = "pistonPunch",
	FixItDrone = "droneRelease",
	HoloDecoy = "domeRaise",
	MechSuit = "forgeMech",
	-- Trickster (id Shadow)
	ShadowStep = "switchSwap",
	SmokeBomb = "vanishAct",
	ShadowClones = "mirrorSplit",
	ChainSickle = "chainWhip",
	NightMark = "cardFlick",
	WallRunStrike = "cardDeal",
	Eclipse = "mirrorHall",
	-- Martial
	SkyStep = "skyStep",
	KiBlast = "kiBlast",
	HundredFists = "flurry",
	CounterPalm = "counterStance",
	DragonRise = "dragonRise",
	SpiritFocus = "focusBreath",
	HeavenfallBeam = "heavenfall",
	-- Juggernaut
	Unstoppable = "ramRush",
	IronHide = "ironPlate",
	GirderSwing = "girderSwing",
	ShockwaveStomp = "slam",
	Bulldoze = "bulldoze",
	Challenge = "challenge",
	SiegeMode = "siege",
	-- Colossus
	GiantStride = "giantStep",
	Grow = "growSurge", -- the Size rework (2026-11-21)
	CarToss = "heave",
	ThunderClap = "clap",
	BoulderFist = "haymaker",
	ShrinkDodge = "shrinkTuck",
	TitanForm = "titanRise",
	-- Beast (2026-11-21)
	Pounce = "pounce",
	PrimalRoar = "primalRoar",
	Maul = "maulRake",
	WildMend = "mendCurl",
	WildBound = "wildBound",
	SavageFrenzy = "frenzyHowl",
	ApexRampage = "apexRampage",
	-- Mind
	PsiPlatform = "levitate",
	Telekinesis = "temple",
	Override = "mindLock",
	MindShield = "psiWard",
	PsychicLink = "linkReach",
	Foresight = "foreseeGaze",
	PsychicStorm = "psiStorm",
	-- Soul (id Spirit, the rework 2026-11-21)
	SpiritRide = "soulExit",
	GuardianRush = "doubleStep",
	SoulChains = "chainHaul",
	WardTotem = "soulFlame",
	GuardianShield = "reaperSweep",
	SpiritSwap = "coreRip",
	AscendedGuardian = "soulColossus",
	-- Light
	LightRail = "markPoint",
	PrismBeam = "blast2",
	RadiantHeal = "radiantOffer",
	Flash = "flash",
	Sanctuary = "wellPlant",
	HaloBlades = "haloThrow",
	Dawnburst = "dawnburst",
	-- Nature (2026-11-21)
	PetalGlide = "petalRise",
	SproutBrood = "seedSow",
	BrambleLash = "brambleWhip",
	RootEruption = "rootHeave",
	PollenBurst = "pollenBloom",
	HeartwoodBloom = "heartwoodVow",
	ElderwoodRising = "elderwoodCall",
	-- Time (2026-11-21)
	SkipAhead = "skipBlink",
	DilationDome = "domeSpread",
	FrozenMoment = "momentLock",
	Rewind = "rewindTurn",
	Quickening = "quickenWind",
	RustOfAges = "rustBreath",
	ZeroHour = "zeroHour",
	-- Dark (2026-11-21)
	UmbraWalk = "umbraSink",
	UmbralLegion = "legionCall",
	InkGrasp = "graspLash",
	DreadPulse = "dreadRoar",
	PitchVeil = "veilCast",
	NightSiphon = "siphonDraw",
	Nightfall = "nightfallHand",
	-- Sound (2026-11-21)
	Supersonic = "machTuck",
	BassDrop = "bassStamp",
	ShatterShriek = "shriekCup",
	Resonance = "forkStrike",
	EchoPulse = "sonarSweep",
	SonicShield = "shieldCross",
	Bassquake = "drumSlam",
	-- Morph (2026-11-21)
	WildWings = "wingBurst",
	ProwlerShift = "prowlPounce",
	RamhornCharge = "ramCharge",
	TendrilGrab = "graspYank",
	TendrilSnare = "snareRise",
	ManyArms = "armsSprout",
	ChimeraStampede = "chimeraRoar",
	-- Reality (2026-11-21)
	UnrealStep = "sketchStep",
	RubberReality = "duckSnap",
	FlipPanel = "panelFlip",
	SketchDrop = "sketchHurl",
	GlitchSlice = "glitchChop",
	WhatIfDouble = "cutoutTada",
	PageTear = "pageRip",
	-- Magnetism (2026-11-21)
	ScrapSurf = "plateHop",
	Attract = "attractHaul",
	PolarityFlip = "polarTwist",
	ScrapOrbit = "orbitSweep",
	PlateRipper = "ripTear",
	RepelWave = "repelThrust",
	-- Energy (2026-11-21)
	PulseBound = "pulseCrouch",
	KineticSink = "sinkOpen",
	PrimedPitch = "pitchWind",
	EnergyLance = "lanceHurl",
	HexBarrier = "hexPlant",
	BurnBright = "burnFlex",
	GoNova = "novaRise",
	-- Gale (2026-11-23)
	JetStream = "jetLean",
	CalmEye = "eyeSpin",
	Updraft = "liftSweep",
	PressureFront = "frontShove",
	LowPressure = "vacuumClaw",
	FairWind = "windBack",
	HowlingFunnel = "funnelCall",
	SearingGaze = "gazeChannel", -- held beams and breaths (2026-11-23): Fire's and Frost's ninth moves
	RimeBreath = "breathBlow",
	IronMaelstrom = "maelstromWind",
	-- Mimic (2026-11-21)
	LiquidSlide = "pourDive",
	RobotGuise = "guiseScan",
	MaterialSkin = "skinSlap",
	BladeArms = "bladeSpin",
	MirrorDouble = "mirrorRaise",
	EchoShot = "echoPalm",
	GrandMimicry = "giantPour",
}
HeroAnim.ABILITY_CLIPS = ABILITY_CLIPS

-- each path's basic attack: alternating hands (HeroAnimator counts the steps of a basic with no combo)
local BASIC_CLIPS: { [string]: { string } } = {
	Volt = { "flick", "flickL" },
	Frost = { "blast", "blastL" },
	Titan = { "punch", "punchL", "uppercut" },
	Pulse = { "shardFan", "shardFanL" }, -- Star Shards (the rework, 2026-11-21)
	Blade = { "slash", "backslash", "overhead" },
	Fire = { "starToss", "starTossL" },
	Earth = { "rockSling", "rockSlingL" }, -- Pebble Barrage (the distinctness pass, 2026-11-21)
	Tide = { "pushPalmL", "pushPalm" },
	Gunslinger = { "lightRifle", "lightRifleB" }, -- Light Rifle (the Rogue rework, 2026-11-21)
	Gadgeteer = { "rivetDrive", "rivetDriveL" }, -- Rivet Driver (the Rogue rework, 2026-11-21)
	Shadow = { "knifeFlick", "knifeFlickL" }, -- Trick Knives (the Rogue rework, 2026-11-21)
	Martial = { "jab", "cross", "frontKick", "palmJab" },
	Juggernaut = { "smash", "smashL" },
	Colossus = { "swipe", "swipeL" },
	Beast = { "clawRake", "clawRakeL", "clawCross", "clawDown" },
	Mind = { "psiFlick", "psiFlickL" },
	Energy = { "kinFlick", "kinFlickL" }, -- Kinetic Bolt (2026-11-21)
	Gale = { "gustFlick", "gustFlickL" }, -- Gust Dart (2026-11-23)
	Spirit = { "phantomPalm", "phantomPalmL" }, -- Phantom Palm (the rework, 2026-11-21)
	Light = { "lance", "lanceL" },
	Nature = { "thornFlick", "thornFlickL" },
	Time = { "tickFlick", "tickFlickL" },
	Dark = { "inkFlick", "inkFlickL" }, -- Gloom Spike (2026-11-21)
	Sound = { "clapPop", "clapPopL" }, -- Sonic Clap (2026-11-21)
	Morph = { "lashWhip", "lashWhipL" }, -- Tendril Lash (2026-11-21)
	Reality = { "panelFlick", "panelFlickL" }, -- Panel Pop (2026-11-21)
	Magnet = { "lodeFlick", "lodeFlickL" }, -- Lodestone Shot (2026-11-21)
	Mimic = { "stretchJab", "stretchJabL" }, -- Quicksilver Jab (2026-11-21)
}
HeroAnim.BASIC_CLIPS = BASIC_CLIPS

-- Every weapon's moves (the weapons polish pass): its M1 combo (4 hits, each a different swing) and Z X C V
type Moves = { combo: { string }, Z: string, X: string, C: string, V: string }
local function W(combo: { string }, z: string, x: string, c: string, v: string): Moves
	return { combo = combo, Z = z, X = x, C = c, V = v }
end
local WEAPON_MOVES: { [number]: Moves } = {
	[1] = W({ "jab", "cross", "hook", "launchUpper" }, "haymaker", "grabSlam", "rush", "groundPound"),
	[2] = W(
		{ "palmJab", "roundhouse", "jab", "spinKick" },
		"counterStance",
		"sweepKick",
		"flyingKick",
		"flurryBurst"
	),
	[3] = W(
		{ "heavyJab", "heavyCross", "hammerFist", "launchUpper" },
		"powerPunch",
		"uppercut",
		"doubleFist",
		"groundPound"
	),
	[4] = W(
		{ "frontKick", "roundhouse", "kneeStrike", "spinKick" },
		"dragonRise",
		"axeKick",
		"kneeRush",
		"tornadoKick"
	),
	[5] = W({ "slash", "backslash", "thrustOne", "overhead" }, "iaiDash", "risingCut", "crescent", "spin"),
	[6] = W({ "iaiDraw", "backslash", "slash", "finisherCut" }, "iaiDash", "sheathe", "crescent", "cutStorm"),
	[7] = W({ "slash", "backslash", "overhead", "finisherCut" }, "throw", "recall", "rend", "spinThrow"),
	[8] = W(
		{ "blunt", "bluntL", "bluntUpper", "overhead" },
		"smashDown",
		"guardSmash",
		"spin",
		"groundPound"
	),
	[9] = W({ "batonTap", "blunt", "bluntL", "bluntUpper" }, "thrustOne", "wideSweep", "throw", "ringSpin"),
	[10] = W({ "stab", "backslash", "stabRise", "slash" }, "vanish", "backstab", "fanThrow", "flipStrike"),
	[11] = W(
		{ "heavy", "heavyBack", "heavyRise", "heavyOver" },
		"wideSweep",
		"chargedOver",
		"spin",
		"groundSplit"
	),
	[12] = W(
		{ "heavy", "heavyBack", "heavyOver", "heavyRise" },
		"grimSpin",
		"groundSplit",
		"leapChop",
		"executioner"
	),
	[13] = W(
		{ "heavy", "heavyOver", "heavyBack", "heavyRise" },
		"uplift",
		"hammerToss",
		"groundPound",
		"meteorHammer"
	),
	[14] = W(
		{ "thrust", "poleSweep", "staffOver", "thrustLunge" },
		"vault",
		"pierce",
		"wideSweep",
		"charge2"
	),
	[15] = W(
		{ "reap", "heavyBack", "heavyRise", "heavyOver" },
		"soulHook",
		"grimSpin",
		"fireWhip",
		"harvest"
	),
	[16] = W(
		{ "thrust", "staffSpin", "poleSweep", "staffOver" },
		"vault",
		"staffSpin",
		"sweepKick",
		"dragonStaff"
	),
	[17] = W({ "slash", "slashL", "crossCut", "spin" }, "iaiDash", "grimSpin", "twinToss", "flipStrike"),
	[18] = W({ "rake", "rakeL", "crossCut", "rake" }, "pounce", "frenzy", "spin", "rush"),
	[19] = W({ "stab", "backslash", "crossCut", "stabRise" }, "saiCatch", "disarm", "twinToss", "pinStorm"),
	[20] = W(
		{ "tonfaJab", "tonfaJabL", "hammerFist", "crossCut" },
		"tonfaGuard",
		"spin",
		"rush",
		"twinHammer"
	),
	[21] = W({ "chuck", "chuckL", "chuckOver", "spin" }, "juggle", "whirlChain", "rush", "flurryBurst"),
	[22] = W(
		{ "shieldBash", "cross", "shieldOver", "shove" },
		"shieldUp",
		"shieldCharge",
		"shieldThrow",
		"bulwarkSlam"
	),
	[23] = W(
		{ "shove", "shieldBash", "shieldOver", "shove" },
		"shieldUp",
		"coverAllies",
		"shieldCharge",
		"bulwarkSlam"
	),
	[24] = W(
		{ "slash", "shieldBash", "backslash", "overhead" },
		"shieldUp",
		"shove",
		"thrustLunge",
		"crescent"
	),
	[25] = W({ "shot", "hipShot", "shot", "hipShot" }, "chargeShot", "spreadShot", "quickDraw", "megaBeam"),
	[26] = W({ "shot", "shotL", "shot", "shotL" }, "spinVolley", "runGun", "crossfire", "bulletStorm"),
	[27] = W(
		{ "rifleShot", "rifleCycle", "rifleShot", "rifleCycle" },
		"chargeShot",
		"spreadShot",
		"cannonShot",
		"railshot"
	),
	[28] = W({ "bowDraw", "bow", "bowDraw", "bow" }, "powerDraw", "splitArrow", "bow", "arrowRain"),
	[29] = W(
		{ "crossShot", "crossReload", "crossShot", "crossReload" },
		"chargeShot",
		"spreadShot",
		"cannonShot",
		"railshot"
	),
	[30] = W(
		{ "cannonShot", "hipShot", "cannonShot", "hipShot" },
		"spreadShot",
		"cannonBrace",
		"cannonGround",
		"megaBeam"
	),
	[31] = W(
		{ "starToss", "starTossL", "sideThrow", "starToss" },
		"fanThrow",
		"sideThrow",
		"smokeSlam",
		"starStorm"
	),
	[32] = W(
		{ "whipLash", "whipSide", "whipLash", "whipCrack" },
		"whipPull",
		"whipCrack",
		"swingCatch",
		"whipCyclone"
	),
	[33] = W({ "fanCut", "backslash", "slash", "fanSpin" }, "gust", "sweep", "fanGlide", "typhoon"),
	[34] = W(
		{ "yoyoThrow", "yoyoSide", "yoyoUp", "yoyoBack" },
		"walkDog",
		"aroundWorld",
		"tetherSnag",
		"cradle"
	),
	[35] = W(
		{ "dartSpin", "dartThrow", "dartKick", "dartThrow" },
		"dartWrap",
		"whirlChain",
		"dartSnap",
		"serpent"
	),
	[36] = W(
		{ "throw", "sideThrow", "starToss", "rangCatch" },
		"sideThrow",
		"rangCatch",
		"fanThrow",
		"spinThrow"
	),
	-- the arsenal 4 (2026-11-21): every move its own clip (Shared.HeroMoves)
	[37] = W(
		{ "tideJab", "thrust", "tideRise", "thrustLunge" },
		"drillSpin",
		"tridentHurl",
		"tridentPlunge",
		"tempestSweep"
	),
	[38] = W(
		{ "orbPoint", "orbSwirl", "orbPoint", "orbThrust" },
		"orbFlourish",
		"orbRaise",
		"wardPlant",
		"orbNovaCast"
	),
	[39] = W(
		{ "cardFlick", "cardFlickL", "cardFlick", "cardSnap" },
		"cardFan",
		"cardDart",
		"cardSlam",
		"cardStorm"
	),
	[40] = W(
		{ "heavy", "rendCross", "heavyRise", "rendFinisher" },
		"mountainCleave",
		"skyfallCrash",
		"crescentGale",
		"skyRend"
	),
}
HeroAnim.WEAPON_MOVES = WEAPON_MOVES
-- a two-handed weapon's own wind-up (the heavy wind-up with the off hand pinned on it), by weapon id; filled with the
-- two-handed copies below
local WINDUP_WEAPON: { [number]: string } = {}
HeroAnim.WINDUP_WEAPON = WINDUP_WEAPON

-- The gadgets (GadgetClient: yours at once, others' from GadgetResult)
HeroAnim.GADGET_CLIPS = {
	GrapplingHook = "grappleFire",
	SmokeBomb = "smokeSlam",
	ShieldDrone = "droneLaunch",
	Decoy = "decoyTap",
} :: { [string]: string }

-- The clip an ability row plays when cast. row: a Config.Abilities row (shape, slot, set, sword, channel,
-- weapon); family: the weapon's family id when row.weapon is set; step: the combo step (1, 2, 3...).
function HeroAnim.castClip(row: any, family: string?, step: number?): string
	local s = math.max(1, step or 1)
	local shape = row.shape or ""
	local moves = row.weapon and WEAPON_MOVES[row.weapon]
	if moves then
		if row.slot == "basic" or row.weaponKey == "M1" then
			return moves.combo[(s - 1) % #moves.combo + 1]
		end
		local key = (moves :: any)[row.weaponKey or ""]
		if key then
			return key
		end
	end
	if row.channel and shape == "bolt" then
		-- a channel loops; a path may give one its own looping hold (Freeze Beam's two palms, 2026-11-21)
		local hold = ABILITY_CLIPS[row.id or ""]
		return if hold and C[hold] and C[hold].loop then hold else "channel"
	end
	local own = ABILITY_CLIPS[row.id or ""]
	if own and not row.weapon then
		return own
	end
	if row.slot == "basic" and not row.weapon then
		local seq = BASIC_CLIPS[row.set or ""]
		if seq then
			return seq[(s - 1) % #seq + 1]
		end
	end
	if row.weapon and family then
		local per = WEAPON_CLIPS[row.weapon] or (HOLD_CLIPS[family] or HOLD_CLIPS.fists).combo
		if row.slot == "basic" or row.weaponKey == "M1" then
			return per[(s - 1) % #per + 1]
		end
		if shape == "dash" or shape == "leap" then
			return "lunge"
		elseif shape == "nova" then
			return if family == "ranged" then "nova" else "spin"
		elseif shape == "area" then
			return if family == "ranged"
				then "shoot"
				else (if family == "two" then "heavyOver" else "overhead")
		elseif shape == "buff" or shape == "field" then
			return if family == "shield" then "block" else "buff"
		end
		return per[3]
	end
	-- the power path's own move for its skills and supers (the basic attack keeps its quick combo)
	local sig = PATH_CLIPS[row.set or ""]
	if sig and row.slot ~= "basic" then
		local pick = sig[SHAPE_GROUP[shape] or "other"] or sig.other
		if pick then
			return pick
		end
	end
	if row.slot == "super" then
		return if shape == "bolt"
				or shape == "line"
				or shape == "cone"
			then "blast2"
			else (SHAPE_CLIPS[shape] or "nova")
	end
	if row.slot == "basic" then
		if row.sword or row.set == "Blade" then
			local seq = { "slash", "backslash", "overhead" }
			return seq[(s - 1) % 3 + 1]
		end
		if shape == "arc" then
			local seq = { "punch", "punchL", "uppercut" }
			return seq[(s - 1) % 3 + 1]
		end
		return if s % 2 == 0 then "blastL" else "blast"
	end
	if (row.sword or row.set == "Blade") and (shape == "arc" or shape == "line") then
		return "overhead"
	end
	return SHAPE_CLIPS[shape] or "blast"
end

-- The held pose while a cast winds up (a cast time or a charge-up): both hands gathered for supers, areas
-- and buffs, the weapon or fists raised high for heavy melee, the hand drawn back for an aimed shot
local HEAVY_SETS = { Titan = true, Juggernaut = true, Colossus = true, Earth = true, Beast = true }
function HeroAnim.windupClip(row: any?, family: string?): string
	if not row then
		return "windup"
	end
	if row.weapon and WINDUP_WEAPON[row.weapon] then
		return WINDUP_WEAPON[row.weapon]
	end
	if row.weapon then
		if family == "two" or family == "one" or family == "fists" or family == "shield" then
			return "windupHeavy"
		end
		return "windup"
	end
	local group = SHAPE_GROUP[row.shape or ""]
	if HEAVY_SETS[row.set or ""] and (row.shape == "arc" or group == "around") then
		return "windupHeavy"
	end
	if row.slot == "super" or group == "around" or group == "self" then
		return "windupBoth"
	end
	return "windup"
end

-- Whether HeroAnimator may hold a clip for a given length (a channel): loops can, one-shots play once
function HeroAnim.loops(name: string): boolean
	local clip = C[name]
	return clip ~= nil and clip.loop == true
end

local function smooth(x: number): number
	return x * x * (3 - 2 * x)
end

-- one joint's angles at time t (seconds into the clip)
function HeroAnim.sampleKeys(keys: { Key }, t: number, dur: number, loop: boolean?): { number }
	local n = #keys
	if n == 1 then
		local k = keys[1]
		return { k[2], k[3], k[4], k[5] }
	end
	if loop then
		t = t % dur
	else
		t = math.clamp(t, 0, dur)
	end
	if t <= keys[1][1] then
		local k = keys[1]
		return { k[2], k[3], k[4], k[5] }
	end
	for i = 1, n - 1 do
		local a, b = keys[i], keys[i + 1]
		if t <= b[1] then
			local span = b[1] - a[1]
			local x = if span > 0 then (t - a[1]) / span else 1
			local f = if a[6] == 1 then x else smooth(x) -- a 6th of 1: linear to the next key (dense keys)
			return {
				a[2] + (b[2] - a[2]) * f,
				a[3] + (b[3] - a[3]) * f,
				a[4] + (b[4] - a[4]) * f,
				a[5] + (b[5] - a[5]) * f,
			}
		end
	end
	local k = keys[n]
	return { k[2], k[3], k[4], k[5] }
end

-- The time to sample a mode clip at: a looping clip runs on the clock, a one-shot one (the flip, the vault, a bound)
-- from when the mode began (2026-11-23: the clock's time was always past a one-shot's end)
function HeroAnim.modeTime(name: string, clock: number, elapsed: number): number
	local clip = C[name]
	if clip and not clip.loop then
		return math.max(0, elapsed)
	end
	return clock
end

function HeroAnim.sample(name: string, t: number): Angles
	local clip = C[name]
	local out: Angles = {}
	if not clip then
		return out
	end
	for joint, keys in clip.joints do
		out[joint] = HeroAnim.sampleKeys(keys, t, clip.dur, clip.loop)
	end
	return out
end

-- how much of an action shows at time t (fades in, holds, fades out; 0 once it is over)
function HeroAnim.actionWeight(t: number, dur: number): number
	if t < 0 or t >= dur then
		return 0
	end
	local fin = math.min(1, t / HeroAnim.fadeIn)
	local fout = math.min(1, (dur - t) / HeroAnim.fadeOut)
	return math.clamp(math.min(fin, fout), 0, 1)
end

-- Two-handed holds (pt-anims, nate's playtest 2026-11-19: "Some of them might need two handed animations"):
-- the weapons held in both hands get copies of their moves and stance whose left arm is solved onto the weapon
-- at every key (Shared.AnimIK.pin, once at load): "@hilt" (greatsword, great axe, warhammer, scythe: the left
-- hand under the right on the grip), "@pole" (spear, bo staff: the left hand ahead on the shaft), "@long" (the
-- rifle and the crossbow: the left hand under the barrel). A move that lets go (the hammer throw) keeps its
-- own arms. The grabbed-robot swings (pt-combat's robot as a weapon) hold it the same way.
HeroAnim.TWO_HAND = {
	hilt = { aim = { 0, -0.707, -0.707 }, gap = -0.75 },
	pole = { aim = { 0, -1, 0 }, gap = 1.3 },
	long = { aim = { 0, -1, 0 }, gap = 1.4 },
} :: { [string]: { aim: { number }, gap: number } }
HeroAnim.TWO_HAND_WEAPON = {
	[11] = "hilt", -- Greatsword
	[12] = "hilt", -- Great Axe
	[13] = "hilt", -- Warhammer
	[14] = "pole", -- Spear
	[15] = "hilt", -- Scythe
	[16] = "pole", -- Bo Staff
	[27] = "long", -- Blaster Rifle
	[29] = "long", -- Crossbow
	[37] = "pole", -- Trident
	[40] = "hilt", -- Skyrend
} :: { [number]: string }
-- moves where the off hand lets go of the weapon (it is thrown, or one hand swings it out)
HeroAnim.ONE_HAND_MOVES =
	{ hammerToss = true, fireWhip = true, sweepKick = true, tridentHurl = true } :: { [string]: boolean }
-- clips that hold a grabbed robot in both hands (HeroAnimator plays them by name)
HeroAnim.ROBOT_SWINGS = { "robotHold", "robotSwing", "robotSwingBack", "robotSlam" }
do
	local AnimIK = if script then require((script :: any).Parent.AnimIK) else (require :: any)("./AnimIK")
	local rig = if script
		then require((script :: any).Parent.Parent:WaitForChild("Config"):WaitForChild("HeroRig"))
		else (require :: any)("../config/HeroRig")
	local art = if script
		then require((script :: any).Parent.Parent:WaitForChild("Config"):WaitForChild("WeaponArt"))
		else (require :: any)("../config/WeaponArt")
	local arm = AnimIK.arm(rig)
	-- each weapon's own gap (item 200): how far along the weapon's line its mesh's grip2 sits from its grip, so
	-- the left hand closes on the shaft or hilt where the Blender mesh has it (the class's gap without a grip2)
	local gaps: { [number]: number } = {}
	for id, class in HeroAnim.TWO_HAND_WEAPON do
		local h, fit = HeroAnim.TWO_HAND[class], art[id]
		if fit and fit.grip and fit.grip2 and fit.grip2.at == fit.grip.at then
			local a, g, g2 = h.aim, fit.grip.pos, fit.grip2.pos
			local l = math.sqrt(a[1] * a[1] + a[2] * a[2] + a[3] * a[3])
			local gap = ((g2[1] - g[1]) * a[1] + (g2[2] - g[2]) * a[2] + (g2[3] - g[3]) * a[3]) / l
			gaps[id] = math.floor(gap * 100 + 0.5) / 100
		end
	end
	function HeroAnim.twoHandGap(id: number): number
		return gaps[id] or HeroAnim.TWO_HAND[HeroAnim.TWO_HAND_WEAPON[id] or "hilt"].gap
	end
	local function sampleAll(clip: Clip, t: number): { [string]: { number } }
		local out = {}
		for joint, keys in clip.joints do
			out[joint] = HeroAnim.sampleKeys(keys, t, clip.dur, false)
		end
		return out
	end
	-- the two-handed copies cost about 0.3 s to solve all at once (the steadier solve, 2026-11-21), so a device
	-- builds each on first use (C's __index) and HeroAnimator warms the rest one a frame (HeroAnim.warm)
	local pending: { [string]: () -> Clip } = {}
	local pendingN = 0
	setmetatable(C, {
		__index = function(t: any, k: any): any
			local build = pending[k]
			if build then
				pending[k] = nil
				pendingN -= 1
				local clip = build()
				rawset(t, k, clip)
				return clip
			end
			return nil
		end,
	})
	-- builds one waiting two-handed copy; false once none are left
	function HeroAnim.warm(): boolean
		local k = next(pending)
		if k == nil then
			return false
		end
		local _ = C[k]
		return pendingN > 0
	end
	local function pinned(name: string, class: string, id: number?): string
		local h = HeroAnim.TWO_HAND[class]
		local gap = if id then HeroAnim.twoHandGap(id) else h.gap
		local pin = name .. "@" .. class .. (if gap == h.gap then "" else tostring(id))
		if not rawget(C :: any, pin) and not pending[pin] then
			local base = C[name]
			local build = function(): Clip
				return AnimIK.pin(base, arm, h.aim, gap, sampleAll)
			end
			if script then
				pending[pin] = build -- on a device: built on first use, or a few a frame by HeroAnim.warm
				pendingN += 1
			else
				C[pin] = build() -- Lune (the tests): every copy at once
			end
		end
		return pin
	end
	HeroAnim.pinned = pinned
	for id, class in HeroAnim.TWO_HAND_WEAPON do
		local m = WEAPON_MOVES[id]
		if m then
			local combo = {}
			for i, c in m.combo do
				combo[i] = if HeroAnim.ONE_HAND_MOVES[c] then c else pinned(c, class, id)
			end
			local function one(c: string): string
				return if HeroAnim.ONE_HAND_MOVES[c] then c else pinned(c, class, id)
			end
			WEAPON_MOVES[id] = W(combo, one(m.Z), one(m.X), one(m.C), one(m.V))
		end
		-- the rifle's stance keeps its own hand-set arms (the solve draws the stock up into the face)
		local stance = HeroAnim.holdClip(id, if class == "long" then "ranged" else "two")
		if stance and class ~= "long" then
			HOLD_WEAPON[id] = pinned(stance, class, id)
			-- a cast time's heavy wind-up keeps both hands on the shaft or hilt too (2026-11-21, nate: "his arms get
			-- twisted up" on two-handed moves; the wind-up was the last two-handed pose with a free off hand)
			WINDUP_WEAPON[id] = pinned("windupHeavy", class, id)
		end
	end
	for _, name in HeroAnim.ROBOT_SWINGS do
		C[name] = AnimIK.pin(C[name], arm, HeroAnim.TWO_HAND.hilt.aim, HeroAnim.TWO_HAND.hilt.gap, sampleAll)
	end
end

return HeroAnim
