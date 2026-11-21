--!strict
-- StealthAnim: the stealth clips (2026-11-21, Config.Stealth), merged into Shared.HeroAnim's CLIPS like ClimbAnim.
-- sneakIdle and sneakWalk are the held crouch (HeroAnimator's state layer, from the Sneaking attribute), takedown
-- and takedownDrop the two takedown blows (from behind: a pounce and a two-handed chop to the robot's off switch;
-- from above: a tucked drop and a double-fist slam), cloakOn the Rogue's cloak swirl.
-- Keys are { t, rx, ry, rz, rootDrop } in degrees, as in HeroAnim. PLACEHOLDER ANIMATION: hand-keyed poses.

local StealthAnim = {}

type Key = { number }
local function K(t: number, rx: number?, ry: number?, rz: number?, py: number?): Key
	return { t, rx or 0, ry or 0, rz or 0, py or 0 }
end
local function hold(rx: number?, ry: number?, rz: number?, py: number?): { Key }
	return { K(0, rx, ry, rz, py) }
end

local C: { [string]: any } = {}

C.sneakIdle = { -- crouched low on the balls of the feet, leaning in, hands up and ready, a slow held breath
	dur = 1.8,
	loop = true,
	joints = {
		Root = { K(0, 0, 0, 0, -1.05), K(0.9, 0, 0, 0, -1.12), K(1.8, 0, 0, 0, -1.05) },
		Waist = { K(0, -24), K(0.9, -27), K(1.8, -24) },
		Neck = { K(0, 20, 6), K(0.9, 22, -6), K(1.8, 20, 6) }, -- the head turns slowly, watching
		RightHip = hold(72, 0, 8),
		LeftHip = hold(58, 0, -10),
		RightKnee = hold(-96),
		LeftKnee = hold(-84),
		RightAnkle = hold(24),
		LeftAnkle = hold(26),
		RightShoulder = { K(0, 34, 0, 10), K(0.9, 30, 0, 12), K(1.8, 34, 0, 10) },
		LeftShoulder = { K(0, 46, 0, -8), K(0.9, 42, 0, -10), K(1.8, 46, 0, -8) },
		RightElbow = hold(76),
		LeftElbow = hold(84),
	},
}

C.sneakWalk = { -- the crouch walk: long low steps heel to toe, the body level, arms out for balance
	dur = 1.1,
	loop = true,
	joints = {
		Root = {
			K(0, 0, 0, 0, -1.0),
			K(0.275, 0, 0, 0, -1.14),
			K(0.55, 0, 0, 0, -1.0),
			K(0.825, 0, 0, 0, -1.14),
			K(1.1, 0, 0, 0, -1.0),
		},
		Waist = { K(0, -22, 6), K(0.55, -22, -6), K(1.1, -22, 6) },
		Neck = hold(20),
		RightHip = { K(0, 96), K(0.55, 38), K(1.1, 96) },
		LeftHip = { K(0, 38), K(0.55, 96), K(1.1, 38) },
		RightKnee = { K(0, -70), K(0.3, -112), K(0.55, -96), K(0.85, -104), K(1.1, -70) },
		LeftKnee = { K(0, -96), K(0.3, -104), K(0.55, -70), K(0.85, -112), K(1.1, -96) },
		RightAnkle = { K(0, 10), K(0.55, 30), K(1.1, 10) },
		LeftAnkle = { K(0, 30), K(0.55, 10), K(1.1, 30) },
		RightShoulder = { K(0, 20, 0, 18), K(0.55, 40, 0, 14), K(1.1, 20, 0, 18) },
		LeftShoulder = { K(0, 40, 0, -14), K(0.55, 20, 0, -18), K(1.1, 40, 0, -14) },
		RightElbow = hold(70),
		LeftElbow = hold(70),
	},
}

C.takedown =
	{ -- from behind: a step in out of the crouch, both hands up, then the chop onto the robot's neck panel
		-- (the blow lands at 0.52 s, with the server's beat, Config.Stealth.takedown.beat)
		dur = 1.1,
		joints = {
			Root = {
				K(0, 0, 0, 0, -1.0),
				K(0.3, 0, 0, 0, 0.2),
				K(0.52, 0, 0, 0, -0.5),
				K(0.8, 0, 0, 0, -0.4),
				K(1.1, 0, 0, 0, 0),
			},
			Waist = { K(0, -20), K(0.3, 16, -18), K(0.52, -46, 10), K(0.8, -38, 6), K(1.1, 0) },
			Neck = { K(0, 18), K(0.3, 10), K(0.52, -18), K(1.1, 0) },
			RightShoulder = {
				K(0, 40, 0, 10),
				K(0.3, 172, 0, 20),
				K(0.52, 46, 0, 8),
				K(0.8, 40, 0, 10),
				K(1.1, 0),
			},
			LeftShoulder = {
				K(0, 40, 0, -10),
				K(0.3, 168, 0, -20),
				K(0.52, 42, 0, -8),
				K(0.8, 40, 0, -10),
				K(1.1, 0),
			},
			RightElbow = { K(0, 70), K(0.3, 40), K(0.52, 6), K(0.8, 20), K(1.1, 0) },
			LeftElbow = { K(0, 70), K(0.3, 44), K(0.52, 8), K(0.8, 22), K(1.1, 0) },
			RightHip = { K(0, 70), K(0.3, 12), K(0.52, 44), K(1.1, 0) },
			LeftHip = { K(0, 56), K(0.3, -14), K(0.52, 20), K(1.1, 0) },
			RightKnee = { K(0, -96), K(0.3, -20), K(0.52, -70), K(1.1, 0) },
			LeftKnee = { K(0, -84), K(0.3, -8), K(0.52, -40), K(1.1, 0) },
		},
	}

C.takedownDrop =
	{ -- from above: a tuck in the air, then both fists slam down as the knees take the landing (0.52 s)
		dur = 1.1,
		joints = {
			Root = {
				K(0, 0, 0, 0, 0.4),
				K(0.34, 0, 0, 0, 0.3),
				K(0.52, 0, 0, 0, -1.3),
				K(0.85, 0, 0, 0, -1.1),
				K(1.1, 0, 0, 0, 0),
			},
			Waist = { K(0, 20), K(0.34, 26), K(0.52, -50), K(0.85, -40), K(1.1, 0) },
			Neck = { K(0, 10), K(0.52, -20), K(1.1, 0) },
			RightShoulder = {
				K(0, 170, 0, 16),
				K(0.34, 176, 0, 12),
				K(0.52, 20, 0, 12),
				K(0.85, 16, 0, 14),
				K(1.1, 0),
			},
			LeftShoulder = {
				K(0, 170, 0, -16),
				K(0.34, 176, 0, -12),
				K(0.52, 20, 0, -12),
				K(0.85, 16, 0, -14),
				K(1.1, 0),
			},
			RightElbow = { K(0, 50), K(0.34, 30), K(0.52, 0), K(1.1, 0) },
			LeftElbow = { K(0, 50), K(0.34, 30), K(0.52, 0), K(1.1, 0) },
			RightHip = { K(0, 90), K(0.34, 100), K(0.52, 80), K(0.85, 76), K(1.1, 0) },
			LeftHip = { K(0, 90), K(0.34, 100), K(0.52, 30), K(0.85, 34), K(1.1, 0) },
			RightKnee = { K(0, -110), K(0.34, -120), K(0.52, -100), K(0.85, -96), K(1.1, 0) },
			LeftKnee = { K(0, -110), K(0.34, -120), K(0.52, -70), K(0.85, -76), K(1.1, 0) },
		},
	}

C.cloakOn = { -- the Rogue's cloak: one arm sweeps across the face like drawing a cape, a half turn, gone
	dur = 0.6,
	joints = {
		Root = { K(0, 0, 0, 0, 0), K(0.25, 0, 34, 0, -0.3), K(0.6, 0, 0, 0, 0) },
		Waist = { K(0, 0), K(0.25, -14, 20), K(0.6, 0) },
		RightShoulder = { K(0, 20, 0, 30), K(0.2, 110, -60, 10), K(0.4, 90, 50, -20), K(0.6, 0) },
		RightElbow = { K(0, 20), K(0.2, 70), K(0.4, 40), K(0.6, 0) },
		LeftShoulder = { K(0, 30, 0, -20), K(0.25, 60, 0, -30), K(0.6, 0) },
		LeftElbow = { K(0, 40), K(0.25, 90), K(0.6, 0) },
		Neck = { K(0, 0), K(0.25, -16, -20), K(0.6, 0) },
	},
}

StealthAnim.CLIPS = C
StealthAnim.walkSpeed = 3 -- a sneaking hero moving faster than this plays sneakWalk
StealthAnim.blowAt = 0.52 -- when the takedown clips land the blow (Config.Stealth.takedown.beat matches it)

return StealthAnim
