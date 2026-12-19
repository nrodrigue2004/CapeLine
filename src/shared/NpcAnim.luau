--!strict
-- NpcAnim: the robots' and the people's clips as data (pt-anims, nate's playtest 2026-11-19: "for animations
-- don't forget about not only the player and everything they can do, but npcs, enemies, bosses"). Same key
-- format and joint frames as Shared.HeroAnim (degrees; on a shoulder +x swings the arm forward and up, right
-- limbs go out with +z; on the waist -x leans forward, +y turns the chest left; on a knee -x bends it), sampled
-- with HeroAnim.sampleKeys, so one sampler serves everyone. A clip moves only the joints it lists.
-- * Robots (EnemyRenderer): per AI kind (Config.Enemies ai) a wind-up held while the server's windup flag is
--   up, a strike per attack event (swing, shot, slam, lob, rally, hook), a hit react and a heavy hit react on
--   EnemyRenderer.impact, and a stagger loop while stunned. Each strike has a readable wind-up, the hit and a
--   recovery; the root's own lean, lunge, coil, recoil and tumble stay EnemyRenderer's code.
-- * People (NpcGestures and CitizenRenderer): idle variety for quest givers, named helpers and standing
--   citizens: talk, wave, point, beckon, shrug, arms crossed, look around, check the time. Upper body only, so
--   the legs keep Roblox's idle (or the giver's stance).
-- PLACEHOLDER ANIMATION: hand-keyed, like HeroAnim, until real animations are made and uploaded.
-- Pure: no Roblox types, so Lune tests it.

local NpcAnim = {}

local HeroAnim = if script then require((script :: any).Parent.HeroAnim) else (require :: any)("./HeroAnim")

type Key = { number }
export type Clip = { dur: number, loop: boolean?, joints: { [string]: { Key } } }

local function K(t: number, rx: number?, ry: number?, rz: number?): Key
	return { t, rx or 0, ry or 0, rz or 0, 0 }
end
local function hold(rx: number?, ry: number?, rz: number?): { Key }
	return { K(0, rx, ry, rz) }
end

-- A strike in five beats: rest, wind-up (a), contact (c), follow-through (f), rest. spec[joint] =
-- { wind, hit, follow? } as { rx, ry, rz }; a joint's rest is its 4th entry (default 0, 0, 0)
local function strike(dur: number, a: number, c: number, spec: { [string]: { { number } } }): Clip
	local f = math.min(c + (1 - c) * 0.45, 0.95)
	local joints: { [string]: { Key } } = {}
	for joint, p in spec do
		local w, h = p[1], p[2]
		local fo = p[3] or { h[1] * 0.9, h[2] * 0.9, h[3] * 0.9 }
		local r = p[4] or { 0, 0, 0 }
		joints[joint] = {
			K(0, r[1], r[2], r[3]),
			K(dur * a, w[1], w[2], w[3]),
			K(dur * c, h[1], h[2], h[3]),
			K(dur * f, fo[1], fo[2], fo[3]),
			K(dur, r[1], r[2], r[3]),
		}
	end
	return { dur = dur, joints = joints }
end

local C: { [string]: Clip } = {}
NpcAnim.CLIPS = C

-- ------------------------------------------------------------------ robots: wind-ups (held loops)
C.windupOverhead = { -- both fists raised for a slam, trembling with the charge
	dur = 0.4,
	loop = true,
	joints = {
		RightShoulder = { K(0, 165, 0, 12), K(0.2, 170, 0, 14), K(0.4, 165, 0, 12) },
		LeftShoulder = { K(0, 165, 0, -12), K(0.2, 170, 0, -14), K(0.4, 165, 0, -12) },
		RightElbow = hold(30),
		LeftElbow = hold(30),
		Waist = { K(0, 16), K(0.2, 18), K(0.4, 16) },
		Neck = hold(-10),
	},
}
C.windupAim = { -- the gun arm levelled, the other hand bracing it, the body set
	dur = 0.5,
	loop = true,
	joints = {
		RightShoulder = { K(0, 90, 0, -6), K(0.25, 91, 0, -6), K(0.5, 90, 0, -6) },
		RightElbow = hold(4),
		LeftShoulder = hold(80, 0, 30),
		LeftElbow = hold(70),
		Waist = hold(4, 16),
		Neck = hold(0, -14),
	},
}
C.windupSwing = { -- one arm cocked back across the chest for a swing
	dur = 0.5,
	loop = true,
	joints = {
		RightShoulder = { K(0, 70, 0, 70), K(0.25, 74, 0, 74), K(0.5, 70, 0, 70) },
		RightElbow = hold(60),
		LeftShoulder = hold(40, 0, -30),
		LeftElbow = hold(60),
		Waist = hold(6, 34),
		Neck = hold(0, -26),
	},
}
C.windupThrow = { -- the throwing arm drawn back behind the head
	dur = 0.5,
	loop = true,
	joints = {
		RightShoulder = { K(0, 150, 0, 30), K(0.25, 154, 0, 32), K(0.5, 150, 0, 30) },
		RightElbow = hold(100),
		LeftShoulder = hold(70, 0, -10),
		LeftElbow = hold(20),
		Waist = hold(12, 26),
		Neck = hold(0, -20),
	},
}
C.windupShield = { -- the shield arm braced, shoulder into it
	dur = 0.6,
	loop = true,
	joints = {
		LeftShoulder = { K(0, 80, 0, 10), K(0.3, 82, 0, 10), K(0.6, 80, 0, 10) },
		LeftElbow = hold(70),
		RightShoulder = hold(30, 0, 20),
		RightElbow = hold(80),
		Waist = hold(-10, -20),
		Neck = hold(6, 16),
	},
}
C.windupClaw = { -- both claws up and spread, ready to rake
	dur = 0.3,
	loop = true,
	joints = {
		RightShoulder = { K(0, 130, 0, 40), K(0.15, 134, 0, 44), K(0.3, 130, 0, 40) },
		LeftShoulder = { K(0, 130, 0, -40), K(0.15, 134, 0, -44), K(0.3, 130, 0, -40) },
		RightElbow = hold(50),
		LeftElbow = hold(50),
		Waist = hold(-14),
		Neck = hold(16),
	},
}
C.windupHook = { -- the hook launcher wound back at the hip
	dur = 0.5,
	loop = true,
	joints = {
		RightShoulder = { K(0, -40, 0, 20), K(0.25, -44, 0, 22), K(0.5, -40, 0, 20) },
		RightElbow = hold(40),
		LeftShoulder = hold(60, 0, -20),
		LeftElbow = hold(30),
		Waist = hold(8, 30),
		Neck = hold(0, -24),
	},
}

-- ------------------------------------------------------------------ robots: strikes (one-shots)
C.hammer = strike(0.55, 0.3, 0.5, { -- both fists from overhead into the ground
	RightShoulder = { { 170, 0, 12 }, { 40, 0, 10 }, { 30, 0, 10 } },
	LeftShoulder = { { 170, 0, -12 }, { 40, 0, -10 }, { 30, 0, -10 } },
	RightElbow = { { 30 }, { 10 }, { 20 } },
	LeftElbow = { { 30 }, { 10 }, { 20 } },
	Waist = { { 18 }, { -40 }, { -34 } },
	Neck = { { -10 }, { 24 }, { 20 } },
	RightHip = { { 0 }, { 40, 0, 10 }, { 36, 0, 10 } },
	LeftHip = { { 0 }, { 40, 0, -10 }, { 36, 0, -10 } },
	RightKnee = { { 0 }, { -60 }, { -54 } },
	LeftKnee = { { 0 }, { -60 }, { -54 } },
})
C.haymaker = strike(0.5, 0.3, 0.5, { -- a big round right
	RightShoulder = { { 60, 0, 80 }, { 90, 0, -20 }, { 80, 0, -40 } },
	RightElbow = { { 90 }, { 10 }, { 20 } },
	LeftShoulder = { { 50, 0, -20 }, { 10, 0, -30 }, { 10, 0, -30 } },
	LeftElbow = { { 80 }, { 90 }, { 90 } },
	Waist = { { 6, 40 }, { -10, -40 }, { -8, -46 } },
	Neck = { { 0, -20 }, { 0, 20 }, { 0, 22 } },
})
C.stab = strike(0.35, 0.35, 0.55, { -- a low thrust from the hip (the Sneak Bot's blade)
	RightShoulder = { { -30, 0, 20 }, { 80, 0, 0 }, { 76, 0, 0 } },
	RightElbow = { { 100 }, { 0 }, { 6 } },
	LeftShoulder = { { 40, 0, -20 }, { -30, 0, -20 }, { -26, 0, -20 } },
	LeftElbow = { { 60 }, { 40 }, { 40 } },
	Waist = { { 8, 30 }, { -22, -20 }, { -18, -16 } },
	Neck = { { 0, -16 }, { 12, 10 }, { 10, 8 } },
})
C.sweep = strike(0.5, 0.35, 0.55, { -- a flat arm sweep across the front (the Warden's bar)
	RightShoulder = { { 90, 0, 90 }, { 90, 0, -50 }, { 86, 0, -70 } },
	RightElbow = { { 20 }, { 4 }, { 6 } },
	LeftShoulder = { { 30, 0, -30 }, { 20, 0, -10 }, { 20, 0, -10 } },
	LeftElbow = { { 60 }, { 60 }, { 60 } },
	Waist = { { 4, 50 }, { -6, -50 }, { -4, -56 } },
	Neck = { { 0, -30 }, { 0, 30 }, { 0, 30 } },
})
C.shieldBash = strike(0.45, 0.3, 0.5, { -- the shield driven forward with the shoulder behind it
	LeftShoulder = { { 60, 0, 20 }, { 92, 0, 6 }, { 88, 0, 6 } },
	LeftElbow = { { 90 }, { 20 }, { 26 } },
	RightShoulder = { { 20, 0, 20 }, { -20, 0, 20 }, { -16, 0, 20 } },
	RightElbow = { { 80 }, { 60 }, { 60 } },
	Waist = { { 8, -30 }, { -20, 20 }, { -16, 16 } },
	Neck = { { 0, 20 }, { 6, -10 }, { 6, -8 } },
})
C.snatch = strike(0.45, 0.3, 0.5, { -- both hands shoot out and grab, then pull it in (the Burglar Bot)
	RightShoulder = { { 40, 0, 30 }, { 95, 0, -6 }, { 60, 0, 10 } },
	LeftShoulder = { { 40, 0, -30 }, { 95, 0, 6 }, { 60, 0, -10 } },
	RightElbow = { { 90 }, { 6 }, { 90 } },
	LeftElbow = { { 90 }, { 6 }, { 90 } },
	Waist = { { 10 }, { -20 }, { 6 } },
	Neck = { { -6 }, { 10 }, { 0 } },
})
C.claw = strike(0.35, 0.3, 0.5, { -- both claws rake down (the Swarmer)
	RightShoulder = { { 140, 0, 40 }, { 40, 0, 10 }, { 20, 0, 10 } },
	LeftShoulder = { { 140, 0, -40 }, { 40, 0, -10 }, { 20, 0, -10 } },
	RightElbow = { { 50 }, { 20 }, { 30 } },
	LeftElbow = { { 50 }, { 20 }, { 30 } },
	Waist = { { 6 }, { -30 }, { -26 } },
	Neck = { { -10 }, { 20 }, { 16 } },
})
C.zap = strike(0.3, 0.2, 0.35, { -- a shot: the gun arm kicks up with the recoil, the chest rocks back
	RightShoulder = { { 86, 0, -4 }, { 106, 0, -4 }, { 96, 0, -4 }, { 90, 0, -4 } },
	RightElbow = { { 4 }, { 14 }, { 8 } },
	Waist = { { 0, 10 }, { 10, 12 }, { 6, 10 } },
	Neck = { { 0, -8 }, { -4, -8 }, { -2, -8 } },
})
C.rifleKick = strike(0.4, 0.2, 0.3, { -- a long shot in both hands: the rifle jumps, the body takes it
	RightShoulder = { { 90, 0, -10 }, { 102, 0, -10 }, { 94, 0, -10 }, { 90, 0, -10 } },
	LeftShoulder = { { 85, 0, 30 }, { 96, 0, 30 }, { 88, 0, 30 }, { 85, 0, 30 } },
	RightElbow = { { 0 }, { 12 }, { 4 } },
	LeftElbow = { { 15 }, { 26 }, { 18 } },
	Waist = { { 0, 8 }, { 14, 8 }, { 8, 8 } },
	Neck = { { 0, -6 }, { -6, -6 }, { -2, -6 } },
})
C.braceShot = strike(0.35, 0.2, 0.3, { -- a turret's or a sentry's shot: both arms forward, the body jolts
	RightShoulder = { { 88, 0, -10 }, { 100, 0, -10 }, { 92, 0, -10 } },
	LeftShoulder = { { 88, 0, 10 }, { 100, 0, 10 }, { 92, 0, 10 } },
	RightElbow = { { 6 }, { 20 }, { 10 } },
	LeftElbow = { { 6 }, { 20 }, { 10 } },
	Waist = { { -4 }, { 12 }, { 6 } },
})
C.lobThrow = strike(0.55, 0.4, 0.58, { -- an overhand throw (the Bomber's charge)
	RightShoulder = { { 155, 0, 30 }, { 60, 0, 10 }, { 20, 0, 0 } },
	RightElbow = { { 110 }, { 10 }, { 20 } },
	LeftShoulder = { { 80, 0, -10 }, { -10, 0, -20 }, { -10, 0, -20 } },
	LeftElbow = { { 20 }, { 50 }, { 50 } },
	Waist = { { 14, 30 }, { -20, -24 }, { -16, -20 } },
	Neck = { { 0, -24 }, { 6, 20 }, { 4, 16 } },
	RightHip = { { -10 }, { 20 }, { 16 } },
	LeftHip = { { 20 }, { -20 }, { -16 } },
})
C.command = strike(0.9, 0.25, 0.4, { -- the Captain points its squad on: arm high and forward, chest out
	RightShoulder = { { 120, 0, 20 }, { 110, 0, 0 }, { 108, 0, 0 } },
	RightElbow = { { 60 }, { 0 }, { 0 } },
	LeftShoulder = { { 10, 0, -30 }, { 0, 0, -40 }, { 0, 0, -40 } },
	LeftElbow = { { 60 }, { 90 }, { 90 } },
	Waist = { { 10, 10 }, { 6, -10 }, { 6, -10 } },
	Neck = { { 10 }, { 6 }, { 6 } },
})
C.hookThrow = strike(0.5, 0.35, 0.5, { -- the Grappler fires its hook arm: swung up from the hip and out
	RightShoulder = { { -40, 0, 20 }, { 95, 0, 0 }, { 90, 0, 0 } },
	RightElbow = { { 40 }, { 0 }, { 0 } },
	LeftShoulder = { { 60, 0, -20 }, { 0, 0, -30 }, { 0, 0, -30 } },
	LeftElbow = { { 30 }, { 70 }, { 70 } },
	Waist = { { 8, 30 }, { -12, -20 }, { -10, -16 } },
	Neck = { { 0, -24 }, { 0, 14 }, { 0, 12 } },
})
C.yank = strike(0.5, 0.25, 0.55, { -- and hauls the line in with both hands, leaning back
	RightShoulder = { { 90, 0, -6 }, { 20, 0, 10 }, { 14, 0, 10 } },
	LeftShoulder = { { 90, 0, 20 }, { 26, 0, -6 }, { 20, 0, -6 } },
	RightElbow = { { 0 }, { 100 }, { 100 } },
	LeftElbow = { { 10 }, { 100 }, { 100 } },
	Waist = { { -10 }, { 24 }, { 20 } },
	Neck = { { 6 }, { -10 }, { -8 } },
})
C.mendHand = strike(0.6, 0.3, 0.5, { -- a medic's repair beam: the hand out, palm forward, steadied
	RightShoulder = { { 70, 0, 10 }, { 90, 0, 0 }, { 88, 0, 0 } },
	RightElbow = { { 40 }, { 6 }, { 6 } },
	LeftShoulder = { { 40, 0, -10 }, { 60, 0, 20 }, { 58, 0, 20 } },
	LeftElbow = { { 60 }, { 70 }, { 70 } },
	Neck = { { 0 }, { -4 }, { -4 } },
})

-- ------------------------------------------------------------------ robots: hit reacts and stagger
C.hit = strike(0.35, 0.18, 0.4, { -- a hit from the front: the chest snaps back, the arms fling
	Waist = { { 18, 8 }, { 8, 2 }, { 4, 0 } },
	Neck = { { -18 }, { -6 }, { -2 } },
	RightShoulder = { { 50, 0, 40 }, { 30, 0, 20 }, { 20, 0, 14 } },
	LeftShoulder = { { 50, 0, -40 }, { 30, 0, -20 }, { 20, 0, -14 } },
	RightElbow = { { 40 }, { 20 }, { 14 } },
	LeftElbow = { { 40 }, { 20 }, { 14 } },
})
C.hitHeavy = strike(0.6, 0.15, 0.45, { -- a heavy hit: thrown back from the waist, a knee buckles, arms wide
	Waist = { { 32, 12 }, { 20, 6 }, { 10, 0 } },
	Neck = { { -26, 0, 10 }, { -12 }, { -6 } },
	RightShoulder = { { 90, 0, 70 }, { 50, 0, 40 }, { 30, 0, 20 } },
	LeftShoulder = { { 90, 0, -70 }, { 50, 0, -40 }, { 30, 0, -20 } },
	RightElbow = { { 20 }, { 30 }, { 20 } },
	LeftElbow = { { 20 }, { 30 }, { 20 } },
	RightHip = { { -16 }, { -10 }, { -4 } },
	LeftHip = { { 24 }, { 14 }, { 6 } },
	LeftKnee = { { -40 }, { -24 }, { -10 } },
})
C.stagger = { -- stunned: arms dangling and swaying, head lolling, the chest circling
	dur = 1.2,
	loop = true,
	joints = {
		Waist = {
			K(0, -14, 10, 6),
			K(0.3, -10, 0, -6),
			K(0.6, -14, -10, 6),
			K(0.9, -10, 0, -6),
			K(1.2, -14, 10, 6),
		},
		Neck = { K(0, -20, -14, 10), K(0.6, -24, 14, -10), K(1.2, -20, -14, 10) },
		RightShoulder = { K(0, 10, 0, 10), K(0.6, -10, 0, 16), K(1.2, 10, 0, 10) },
		LeftShoulder = { K(0, -10, 0, -16), K(0.6, 10, 0, -10), K(1.2, -10, 0, -16) },
		RightElbow = hold(26),
		LeftElbow = hold(26),
		RightKnee = { K(0, -14), K(0.6, -24), K(1.2, -14) },
		LeftKnee = { K(0, -24), K(0.6, -14), K(1.2, -24) },
	},
}

-- ------------------------------------------------------------------ an evil twin moving like its hero
-- (Everything Left 695): the crouch before its gap closer (held while the ring shows), then one clip per pick's
-- closer, long enough to cover the flight (EnemyRenderer moves the root along the server's arc)
C.twinCrouch = { -- knees bent, arms swung back, chest down: about to spring
	dur = 0.4,
	loop = true,
	joints = {
		Waist = { K(0, -24), K(0.2, -28), K(0.4, -24) },
		Neck = hold(16),
		RightShoulder = hold(-50, 0, 10),
		LeftShoulder = hold(-50, 0, -10),
		RightElbow = hold(20),
		LeftElbow = hold(20),
		RightHip = hold(46),
		LeftHip = hold(46),
		RightKnee = hold(-70),
		LeftKnee = hold(-70),
	},
}
C.twinSwoop = { -- flight: both fists out ahead, legs together behind, a slight roll on the way
	dur = 1.1,
	joints = {
		Waist = { K(0, -30), K(0.5, -36, 0, 6), K(1.1, -30) },
		Neck = hold(30),
		RightShoulder = { K(0, 120, 0, 6), K(0.2, 170, 0, 4), K(1.1, 170, 0, 4) },
		LeftShoulder = { K(0, 120, 0, -6), K(0.2, 170, 0, -4), K(1.1, 170, 0, -4) },
		RightElbow = hold(4),
		LeftElbow = hold(4),
		RightHip = hold(-14),
		LeftHip = hold(-10),
		RightKnee = hold(-8),
		LeftKnee = hold(-14),
	},
}
C.twinRush = { -- super-speed: a hard forward lean, arms knifing back, legs a blur
	dur = 0.45,
	joints = {
		Waist = hold(-40),
		Neck = hold(30),
		RightShoulder = hold(-70, 0, 8),
		LeftShoulder = hold(-70, 0, -8),
		RightElbow = hold(10),
		LeftElbow = hold(10),
		RightHip = { K(0, 70), K(0.11, -30), K(0.22, 70), K(0.33, -30), K(0.45, 70) },
		LeftHip = { K(0, -30), K(0.11, 70), K(0.22, -30), K(0.33, 70), K(0.45, -30) },
		RightKnee = { K(0, -20), K(0.11, -80), K(0.22, -20), K(0.33, -80), K(0.45, -20) },
		LeftKnee = { K(0, -80), K(0.11, -20), K(0.22, -80), K(0.33, -20), K(0.45, -80) },
	},
}
C.twinLeap = { -- leaping: springs up straight, tucks at the top, then both fists come down for the pound
	dur = 1.1,
	joints = {
		Waist = { K(0, 6), K(0.45, -30), K(0.85, -20), K(1.1, -36) },
		RightShoulder = { K(0, 150, 0, 10), K(0.45, 60, 0, 20), K(0.85, 170, 0, 10), K(1.1, 60, 0, 8) },
		LeftShoulder = { K(0, 150, 0, -10), K(0.45, 60, 0, -20), K(0.85, 170, 0, -10), K(1.1, 60, 0, -8) },
		RightElbow = { K(0, 4), K(0.45, 90), K(0.85, 20), K(1.1, 10) },
		LeftElbow = { K(0, 4), K(0.45, 90), K(0.85, 20), K(1.1, 10) },
		RightHip = { K(0, -6), K(0.45, 90), K(0.85, 40), K(1.1, 50) },
		LeftHip = { K(0, -6), K(0.45, 90), K(0.85, 40), K(1.1, 50) },
		RightKnee = { K(0, 0), K(0.45, -110), K(0.85, -40), K(1.1, -70) },
		LeftKnee = { K(0, 0), K(0.45, -110), K(0.85, -40), K(1.1, -70) },
	},
}
C.twinFlip = { -- acrobat: a tight tuck through the flip, opening out to land
	dur = 0.8,
	joints = {
		Waist = { K(0, -20), K(0.2, -60), K(0.5, -60, 0, 0), K(0.8, -10) },
		Neck = { K(0, 0), K(0.2, 30), K(0.5, 30), K(0.8, 0) },
		RightShoulder = { K(0, 40, 0, 10), K(0.2, 80, 0, 30), K(0.5, 80, 0, 30), K(0.8, 40, 0, 40) },
		LeftShoulder = { K(0, 40, 0, -10), K(0.2, 80, 0, -30), K(0.5, 80, 0, -30), K(0.8, 40, 0, -40) },
		RightElbow = { K(0, 20), K(0.2, 110), K(0.5, 110), K(0.8, 20) },
		LeftElbow = { K(0, 20), K(0.2, 110), K(0.5, 110), K(0.8, 20) },
		RightHip = { K(0, 20), K(0.2, 110), K(0.5, 110), K(0.8, 30) },
		LeftHip = { K(0, 20), K(0.2, 110), K(0.5, 110), K(0.8, 30) },
		RightKnee = { K(0, -20), K(0.2, -130), K(0.5, -130), K(0.8, -40) },
		LeftKnee = { K(0, -20), K(0.2, -130), K(0.5, -130), K(0.8, -40) },
	},
}
C.twinSwing = { -- swing: the right arm up on the line, the legs swinging through, a kick to land
	dur = 1.0,
	joints = {
		Waist = { K(0, 6), K(0.5, -12), K(1.0, -20) },
		RightShoulder = hold(175, 0, 8),
		RightElbow = hold(6),
		LeftShoulder = { K(0, 30, 0, -30), K(0.5, 50, 0, -40), K(1.0, 90, 0, -20) },
		LeftElbow = hold(40),
		RightHip = { K(0, -30), K(0.5, 50), K(0.85, 90), K(1.0, 70) },
		LeftHip = { K(0, -20), K(0.5, 40), K(0.85, 20), K(1.0, 10) },
		RightKnee = { K(0, -40), K(0.5, -60), K(0.85, -4), K(1.0, -10) },
		LeftKnee = { K(0, -30), K(0.5, -80), K(0.85, -60), K(1.0, -50) },
	},
}
C.twinWallRun = { -- (gaps129) a wall run (Super-speed, Acrobat): high knees driving up the face, arms pumping
	-- (EnemyRenderer lays the body back off the wall while it climbs, so the feet run on the face)
	dur = 0.5,
	loop = true,
	joints = {
		Waist = hold(-14),
		Neck = hold(24),
		RightShoulder = {
			K(0, 60, 0, 8),
			K(0.125, -50, 0, 8),
			K(0.25, 60, 0, 8),
			K(0.375, -50, 0, 8),
			K(0.5, 60, 0, 8),
		},
		LeftShoulder = {
			K(0, -50, 0, -8),
			K(0.125, 60, 0, -8),
			K(0.25, -50, 0, -8),
			K(0.375, 60, 0, -8),
			K(0.5, -50, 0, -8),
		},
		RightElbow = hold(70),
		LeftElbow = hold(70),
		RightHip = { K(0, 95), K(0.125, 10), K(0.25, 95), K(0.375, 10), K(0.5, 95) },
		LeftHip = { K(0, 10), K(0.125, 95), K(0.25, 10), K(0.375, 95), K(0.5, 10) },
		RightKnee = { K(0, -100), K(0.125, -20), K(0.25, -100), K(0.375, -20), K(0.5, -100) },
		LeftKnee = { K(0, -20), K(0.125, -100), K(0.25, -20), K(0.375, -100), K(0.5, -20) },
	},
}
C.twinZip =
	{ -- (gaps129) a zip up its line to a roof: hung from the right hand, legs together, the pop over the top
		dur = 1.0,
		joints = {
			Waist = { K(0, -6), K(0.75, -10), K(1.0, -30) },
			Neck = hold(-10),
			RightShoulder = { K(0, 175, 0, 4), K(0.75, 175, 0, 4), K(1.0, 120, 0, 20) },
			RightElbow = { K(0, 4), K(0.75, 10), K(1.0, 30) },
			LeftShoulder = { K(0, 150, 0, -10), K(0.75, 160, 0, -10), K(1.0, 60, 0, -30) },
			LeftElbow = { K(0, 20), K(0.75, 20), K(1.0, 40) },
			RightHip = { K(0, -10), K(0.75, -6), K(1.0, 70) },
			LeftHip = { K(0, -4), K(0.75, 0), K(1.0, 60) },
			RightKnee = { K(0, -14), K(0.75, -10), K(1.0, -90) },
			LeftKnee = { K(0, -20), K(0.75, -14), K(1.0, -80) },
		},
	}

-- ------------------------------------------------------------------ the side quest creatures (Everything Left 217)
-- The Bramblebeast (a lumbering crop beast), the Wind-Up Giant (a stiff clockwork tin soldier) and the Voidhound
-- (a hunting machine from the stars) move like what they are, not like a Brute Bot or a Captain: each has its own
-- wind-up, strikes and hit reacts over the same server timings (NpcAnim.CREATURE; EnemyRenderer names the creature
-- from its kind or its dress). PLACEHOLDER ANIMATION like the rest.
C.brambleRear = { -- rears up on its hind legs, both bramble arms high and wide, the head thrown back, swaying
	dur = 0.6,
	loop = true,
	joints = {
		Waist = { K(0, 18, -6), K(0.3, 22, 6), K(0.6, 18, -6) },
		Neck = { K(0, 24), K(0.3, 30), K(0.6, 24) },
		RightShoulder = { K(0, 150, 0, 50), K(0.3, 160, 0, 56), K(0.6, 150, 0, 50) },
		LeftShoulder = { K(0, 150, 0, -50), K(0.3, 160, 0, -56), K(0.6, 150, 0, -50) },
		RightElbow = hold(50),
		LeftElbow = hold(50),
		RightKnee = hold(-24),
		LeftKnee = hold(-24),
	},
}
C.brambleSmash = strike(0.9, 0.3, 0.55, { -- both arms crash down together, the whole body folding into it
	Waist = { { 20 }, { -50 }, { -40 } },
	Neck = { { 20 }, { -20 }, { -14 } },
	RightShoulder = { { 165, 0, 30 }, { 40, 0, 10 }, { 30, 0, 10 } },
	LeftShoulder = { { 165, 0, -30 }, { 40, 0, -10 }, { 30, 0, -10 } },
	RightElbow = { { 50 }, { 0 }, { 10 } },
	LeftElbow = { { 50 }, { 0 }, { 10 } },
	RightKnee = { { -20 }, { -60 }, { -50 } },
	LeftKnee = { { -20 }, { -60 }, { -50 } },
})
C.brambleSwipe =
	strike(0.7, 0.3, 0.55, { -- a wide raking swipe, the vines trailing: the chest twists right through it
		Waist = { { 0, 40 }, { 0, -50 }, { 0, -40 } },
		RightShoulder = { { 90, 0, 80 }, { 80, 0, -10 }, { 70, 0, -20 } },
		RightElbow = { { 70 }, { 10 }, { 20 } },
		LeftShoulder = { { 30, 0, -40 }, { 60, 0, -20 }, { 50, 0, -20 } },
		Neck = { { 0, 20 }, { 0, -20 }, { 0, -16 } },
	})
C.brambleFlinch =
	strike(0.5, 0.2, 0.45, { -- a hit rocks it like a tree in the wind: the top sways back, the arms shake
		Waist = { { 0 }, { 24, 0, 10 }, { 16, 0, -6 } },
		Neck = { { 0 }, { 30 }, { 20 } },
		RightShoulder = { { 40, 0, 30 }, { 70, 0, 60 }, { 50, 0, 40 } },
		LeftShoulder = { { 40, 0, -30 }, { 70, 0, -60 }, { 50, 0, -40 } },
	})
C.giantWind = { -- the clockwork winds: stiff jerks, the key arm cranking round on the beat, the head ticking
	dur = 0.8,
	loop = true,
	joints = {
		RightShoulder = {
			K(0, 90, 0, 0),
			K(0.19, 90, 0, 0),
			K(0.2, 90, 0, 40),
			K(0.39, 90, 0, 40),
			K(0.4, 90, 0, 80),
			K(0.59, 90, 0, 80),
			K(0.6, 90, 0, 40),
			K(0.79, 90, 0, 40),
			K(0.8, 90, 0, 0),
		},
		RightElbow = hold(90),
		LeftShoulder = hold(10, 0, -10),
		Neck = { K(0, 0, 0), K(0.39, 0, 0), K(0.4, 0, 15), K(0.79, 0, 15), K(0.8, 0, 0) },
		Waist = hold(-4),
	},
}
C.giantChop =
	strike(0.8, 0.35, 0.5, { -- a tin soldier's chop: the arm locks straight up, then drops in one stiff swing
		RightShoulder = { { 180, 0, 6 }, { 30, 0, 6 }, { 30, 0, 6 } },
		RightElbow = { { 0 }, { 0 }, { 0 } },
		LeftShoulder = { { -20 }, { 10 }, { 10 } },
		Waist = { { 6 }, { -16 }, { -16 } },
		Neck = { { 0 }, { -6 }, { -6 } },
	})
C.giantStomp =
	strike(1.0, 0.4, 0.55, { -- a marching stomp: the leg lifts dead straight to the hip, then slams down
		RightHip = { { 90 }, { 0 }, { -4 } },
		RightKnee = { { 0 }, { 0 }, { -10 } },
		LeftKnee = { { -10 }, { -24 }, { -20 } },
		RightShoulder = { { -40 }, { 40 }, { 30 } },
		LeftShoulder = { { 40 }, { -40 }, { -30 } },
		Waist = { { 6 }, { -10 }, { -8 } },
	})
C.giantWobble = { -- stunned: its spring has run down, it ticks side to side, arms locked at its sides
	dur = 1.0,
	loop = true,
	joints = {
		Waist = {
			K(0, 0, 10),
			K(0.24, 0, 10),
			K(0.25, 0, -10),
			K(0.74, 0, -10),
			K(0.75, 0, 10),
			K(1.0, 0, 10),
		},
		Neck = { K(0, 20, 0, -12), K(0.5, 20, 0, 12), K(1.0, 20, 0, -12) },
		RightShoulder = hold(0, 0, 4),
		LeftShoulder = hold(0, 0, -4),
	},
}
C.giantJolt = strike(0.4, 0.15, 0.4, { -- a hit: a stiff jolt, the whole tin body ringing back in one piece
	Waist = { { 0 }, { 14 }, { 10 } },
	Neck = { { 0 }, { 10 }, { 8 } },
	RightShoulder = { { 0 }, { 20, 0, 20 }, { 14, 0, 14 } },
	LeftShoulder = { { 0 }, { 20, 0, -20 }, { 14, 0, -14 } },
})
C.houndCrouch = { -- a hunter on the scent: low, chest forward, one hand to the visor, the head sweeping
	dur = 1.0,
	loop = true,
	joints = {
		Waist = hold(-34),
		Neck = { K(0, 30, -20), K(0.5, 30, 20), K(1.0, 30, -20) },
		RightShoulder = hold(150, 0, 10),
		RightElbow = hold(110),
		LeftShoulder = hold(40, 0, -30),
		LeftElbow = hold(30),
		RightHip = hold(50),
		LeftHip = hold(30),
		RightKnee = hold(-70),
		LeftKnee = hold(-50),
	},
}
C.houndHowl = strike(1.2, 0.3, 0.5, { -- the call to its drones: chest up, head back, both arms flung out
	Waist = { { -20 }, { 26 }, { 20 } },
	Neck = { { 20 }, { 44 }, { 36 } },
	RightShoulder = { { 30, 0, 20 }, { 100, 0, 80 }, { 90, 0, 70 } },
	LeftShoulder = { { 30, 0, -20 }, { 100, 0, -80 }, { 90, 0, -70 } },
	RightElbow = { { 60 }, { 10 }, { 14 } },
	LeftElbow = { { 60 }, { 10 }, { 14 } },
})
C.houndPoint =
	strike(0.6, 0.3, 0.45, { -- it points its drones at you: the arm snaps out level, the head follows
		RightShoulder = { { 60, 0, 30 }, { 92, 0, 0 }, { 90, 0, 0 } },
		RightElbow = { { 90 }, { 0 }, { 0 } },
		Waist = { { 0, 20 }, { 0, -10 }, { 0, -8 } },
		Neck = { { 0, 10 }, { 0, -6 }, { 0, -4 } },
	})
C.houndPounce =
	strike(0.7, 0.35, 0.55, { -- a pounce: coiled low, then both claws forward with the body behind them
		Waist = { { -40 }, { -10 }, { -16 } },
		RightShoulder = { { 20, 0, 30 }, { 120, 0, 10 }, { 110, 0, 10 } },
		LeftShoulder = { { 20, 0, -30 }, { 120, 0, -10 }, { 110, 0, -10 } },
		RightElbow = { { 100 }, { 10 }, { 20 } },
		LeftElbow = { { 100 }, { 10 }, { 20 } },
		RightKnee = { { -80 }, { -10 }, { -20 } },
		LeftKnee = { { -80 }, { -20 }, { -30 } },
	})

-- Each creature's own clips over its brain's (NpcAnim.robotClip's `who`); a missing event falls through
NpcAnim.CREATURE = {
	Bramblebeast = {
		windup = "brambleRear",
		slam = "brambleSmash",
		swing = "brambleSwipe",
		hit = "brambleFlinch",
		hitHeavy = "brambleFlinch",
	},
	WindupGiant = {
		windup = "giantWind",
		swing = "giantChop",
		slam = "giantStomp",
		shot = "giantChop",
		hit = "giantJolt",
		hitHeavy = "giantJolt",
		stagger = "giantWobble",
	},
	Voidhound = {
		windup = "houndCrouch",
		rally = "houndHowl",
		shot = "houndPoint",
		swing = "houndPounce",
		slam = "houndPounce",
	},
} :: { [string]: { [string]: string } }

-- Each AI kind's clips (Config.Enemies ai): what it holds on a wind-up and what each attack event plays.
-- Events: swing (CombatEvents SWING), shot (SHOT), hook (a Grappler's shot), slam (SLAM), lob (LOB), rally.
-- A missing event falls back to NpcAnim.DEFAULT; "hit", "hitHeavy" and "stagger" are everyone's.
NpcAnim.DEFAULT = {
	windup = "windupOverhead",
	swing = "haymaker",
	shot = "zap",
	hook = "hookThrow",
	slam = "hammer",
	lob = "lobThrow",
	rally = "command",
	pull = "yank",
	mend = "mendHand",
	-- an evil twin's gap closer (Everything Left 695; CombatClient's TRAVEL): every brain the same
	travelWind = "twinCrouch",
	travel_swoop = "twinSwoop",
	travel_rush = "twinRush",
	travel_leap = "twinLeap",
	travel_flip = "twinFlip",
	travel_swing = "twinSwing",
	travel_wallrun = "twinWallRun", -- (gaps129) an enemy hero's wall run and zip (DuelSim)
	travel_zip = "twinZip",
} :: { [string]: string }
NpcAnim.AI = {
	flyer = { windup = "windupAim", swing = "claw", shot = "zap", slam = "hammer" },
	thief = { windup = "windupSwing", swing = "snatch", shot = "zap" },
	sneak = { windup = "windupSwing", swing = "stab" },
	brute = { windup = "windupOverhead", swing = "haymaker", slam = "hammer", shot = "zap" },
	sentry = { windup = "windupAim", shot = "braceShot", swing = "sweep" },
	guard = { windup = "windupShield", swing = "shieldBash", slam = "hammer" },
	captain = { windup = "windupAim", rally = "command", shot = "zap", swing = "haymaker" },
	sniper = { windup = "windupAim", shot = "rifleKick", swing = "haymaker" },
	bomber = { windup = "windupThrow", lob = "lobThrow", shot = "zap", swing = "haymaker" },
	medic = { windup = "windupAim", shot = "zap", mend = "mendHand", swing = "haymaker" },
	swarm = { windup = "windupClaw", swing = "claw", slam = "claw" },
	mimic = { windup = "windupSwing", swing = "haymaker", shot = "zap" },
	grappler = {
		windup = "windupHook",
		shot = "hookThrow",
		hook = "hookThrow",
		pull = "yank",
		swing = "haymaker",
	},
} :: { [string]: { [string]: string } }
NpcAnim.EVENTS = { "windup", "swing", "shot", "hook", "slam", "lob", "rally", "pull", "mend" }

-- the clip a robot of AI kind `ai` plays for `event` (nil: none); who: a side quest creature's own set first
function NpcAnim.robotClip(ai: string?, event: string, who: string?): string?
	local mine = who and NpcAnim.CREATURE[who]
	if mine and mine[event] then
		return mine[event]
	end
	if event == "hit" or event == "hitHeavy" or event == "stagger" then
		return event
	end
	local own = ai and NpcAnim.AI[ai]
	return (own and own[event]) or NpcAnim.DEFAULT[event]
end

-- ------------------------------------------------------------------ people: idle variety (upper body)
C.talk = { -- talking with the hands: one hand opens out, the other follows, the head nods
	dur = 2.4,
	loop = true,
	joints = {
		RightShoulder = {
			K(0, 20, 0, 10),
			K(0.6, 46, 0, 20),
			K(1.2, 30, 0, 14),
			K(1.8, 50, 0, 24),
			K(2.4, 20, 0, 10),
		},
		RightElbow = { K(0, 60), K(0.6, 80), K(1.2, 70), K(1.8, 86), K(2.4, 60) },
		LeftShoulder = { K(0, 10, 0, -8), K(0.9, 30, 0, -18), K(1.6, 14, 0, -10), K(2.4, 10, 0, -8) },
		LeftElbow = { K(0, 40), K(0.9, 70), K(1.6, 50), K(2.4, 40) },
		RightWrist = { K(0, 0, 0, 0), K(0.6, 0, -30, 0), K(1.8, 0, -40, 0), K(2.4, 0, 0, 0) },
		Neck = { K(0, 0), K(0.4, -8), K(0.8, 2), K(1.4, -6), K(2.0, 2, 6), K(2.4, 0) },
		Waist = { K(0, 0, 0), K(1.2, 0, 6), K(2.4, 0, 0) },
	},
}
C.wave = { -- a big friendly wave, the hand rocking side to side
	dur = 1.8,
	joints = {
		RightShoulder = {
			K(0, 0, 0, 0),
			K(0.3, 20, 0, 150),
			K(0.6, 20, 0, 160),
			K(0.9, 20, 0, 140),
			K(1.2, 20, 0, 160),
			K(1.5, 20, 0, 145),
			K(1.8, 0, 0, 0),
		},
		RightElbow = {
			K(0, 0),
			K(0.3, 40),
			K(0.6, 20),
			K(0.9, 50),
			K(1.2, 20),
			K(1.5, 40),
			K(1.8, 0),
		},
		Neck = { K(0, 0), K(0.3, 4, 0, -6), K(1.5, 4, 0, -6), K(1.8, 0) },
		Waist = { K(0, 0), K(0.3, 0, 0, -4), K(1.5, 0, 0, -4), K(1.8, 0) },
	},
}
C.point = { -- pointing off to one side ("that way"), the head turning with it
	dur = 2.0,
	joints = {
		RightShoulder = { K(0, 0), K(0.35, 92, 0, 40), K(1.6, 92, 0, 40), K(2.0, 0) },
		RightElbow = { K(0, 0), K(0.35, 0), K(1.6, 0), K(2.0, 0) },
		LeftShoulder = { K(0, 0), K(0.35, 0, 0, -6), K(1.6, 0, 0, -6), K(2.0, 0) },
		Neck = { K(0, 0), K(0.35, 0, -30), K(1.6, 0, -30), K(2.0, 0) },
		Waist = { K(0, 0), K(0.35, 0, -14), K(1.6, 0, -14), K(2.0, 0) },
	},
}
C.beckon = { -- "come here": the arm forward, the hand curling in twice
	dur = 1.8,
	joints = {
		RightShoulder = { K(0, 0), K(0.3, 70, 0, 10), K(1.5, 70, 0, 10), K(1.8, 0) },
		RightElbow = { K(0, 0), K(0.3, 20), K(0.6, 90), K(0.9, 20), K(1.2, 90), K(1.5, 30), K(1.8, 0) },
		Neck = { K(0, 0), K(0.3, -6), K(1.5, -6), K(1.8, 0) },
	},
}
C.shrug = { -- a shrug: shoulders up, palms open out
	dur = 1.2,
	joints = {
		RightShoulder = { K(0, 0), K(0.3, 20, 0, 34), K(0.8, 20, 0, 34), K(1.2, 0) },
		LeftShoulder = { K(0, 0), K(0.3, 20, 0, -34), K(0.8, 20, 0, -34), K(1.2, 0) },
		RightElbow = { K(0, 0), K(0.3, 90), K(0.8, 90), K(1.2, 0) },
		LeftElbow = { K(0, 0), K(0.3, 90), K(0.8, 90), K(1.2, 0) },
		RightWrist = { K(0, 0), K(0.3, 0, 0, 30), K(0.8, 0, 0, 30), K(1.2, 0) },
		LeftWrist = { K(0, 0), K(0.3, 0, 0, -30), K(0.8, 0, 0, -30), K(1.2, 0) },
		Neck = { K(0, 0), K(0.3, 0, 0, 10), K(0.8, 0, 0, 10), K(1.2, 0) },
	},
}
C.armsCrossed = { -- arms folded, waiting, the weight shifting
	dur = 3.0,
	loop = true,
	joints = {
		RightShoulder = hold(40, 0, -30),
		LeftShoulder = hold(36, 0, 30),
		RightElbow = hold(110),
		LeftElbow = hold(116),
		Waist = { K(0, 0, 0, 2), K(1.5, 0, 0, -2), K(3.0, 0, 0, 2) },
		Neck = { K(0, 0, 0), K(1.0, 0, 10), K(2.0, 0, -6), K(3.0, 0, 0) },
	},
}
C.lookAround = { -- glancing left, then right, a hand shading the eyes
	dur = 3.0,
	joints = {
		Neck = { K(0, 0), K(0.6, 4, 40), K(1.3, 4, 40), K(1.9, 4, -40), K(2.6, 4, -40), K(3.0, 0) },
		Waist = { K(0, 0), K(0.6, 0, 12), K(1.3, 0, 12), K(1.9, 0, -12), K(2.6, 0, -12), K(3.0, 0) },
		RightShoulder = { K(0, 0), K(0.5, 118, 0, -28), K(2.5, 118, 0, -28), K(3.0, 0) },
		RightElbow = { K(0, 0), K(0.5, 118), K(2.5, 118), K(3.0, 0) },
	},
}
C.checkTime = { -- a look at the wrist
	dur = 1.6,
	joints = {
		LeftShoulder = { K(0, 0), K(0.35, 60, 0, 20), K(1.2, 60, 0, 20), K(1.6, 0) },
		LeftElbow = { K(0, 0), K(0.35, 100), K(1.2, 100), K(1.6, 0) },
		Neck = { K(0, 0), K(0.35, -24, 10), K(1.2, -24, 10), K(1.6, 0) },
	},
}

-- ------------------------------------------------------------------ the Ceremony's crowd and stage (first-30)
-- (first-30, 2026-11-20: the prologue crowd's cheer and the stage's wave were two shoulder sines; these are whole
-- body loops: a hop on the Root, bent knees on the dip, elbows pumping. PLACEHOLDER ANIMATION like the rest.)
local function lift(t: number, py: number): Key
	return { t, 0, 0, 0, py }
end
C.cheer = { -- both fists up, pumping, a little hop on every pump
	dur = 0.8,
	loop = true,
	joints = {
		RightShoulder = { K(0, 150, 0, 18), K(0.4, 172, 0, 10), K(0.8, 150, 0, 18) },
		LeftShoulder = { K(0, 172, 0, -10), K(0.4, 150, 0, -18), K(0.8, 172, 0, -10) },
		RightElbow = { K(0, 40), K(0.4, 8), K(0.8, 40) },
		LeftElbow = { K(0, 8), K(0.4, 40), K(0.8, 8) },
		Neck = hold(14),
		Waist = { K(0, 4, 0, 3), K(0.4, 4, 0, -3), K(0.8, 4, 0, 3) },
		RightKnee = { K(0, -6), K(0.2, -22), K(0.4, -6), K(0.6, -22), K(0.8, -6) },
		LeftKnee = { K(0, -6), K(0.2, -22), K(0.4, -6), K(0.6, -22), K(0.8, -6) },
		RightHip = { K(0, 0), K(0.2, 12), K(0.4, 0), K(0.6, 12), K(0.8, 0) },
		LeftHip = { K(0, 0), K(0.2, 12), K(0.4, 0), K(0.6, 12), K(0.8, 0) },
		Root = { lift(0, 0.3), lift(0.2, -0.15), lift(0.4, 0.3), lift(0.6, -0.15), lift(0.8, 0.3) },
	},
}
C.cheerPump = { -- one fist punching the air, the other hand on the hip
	dur = 0.6,
	loop = true,
	joints = {
		RightShoulder = { K(0, 130, 0, 12), K(0.25, 176, 0, 6), K(0.6, 130, 0, 12) },
		RightElbow = { K(0, 80), K(0.25, 6), K(0.6, 80) },
		LeftShoulder = hold(-10, 0, -38),
		LeftElbow = hold(96),
		Neck = { K(0, 10), K(0.25, 18), K(0.6, 10) },
		Waist = { K(0, 0, 6), K(0.25, 4, 10), K(0.6, 0, 6) },
		RightKnee = { K(0, -14), K(0.3, -4), K(0.6, -14) },
		LeftKnee = { K(0, -14), K(0.3, -4), K(0.6, -14) },
		Root = { lift(0, -0.1), lift(0.25, 0.2), lift(0.6, -0.1) },
	},
}
C.clap = { -- clapping up high, rocking on the feet
	dur = 0.5,
	loop = true,
	joints = {
		RightShoulder = { K(0, 105, 0, 24), K(0.25, 112, 0, -4), K(0.5, 105, 0, 24) },
		LeftShoulder = { K(0, 105, 0, -24), K(0.25, 112, 0, 4), K(0.5, 105, 0, -24) },
		RightElbow = hold(55),
		LeftElbow = hold(55),
		Neck = hold(8),
		Waist = { K(0, 2, -4), K(0.25, 2, 4), K(0.5, 2, -4) },
		Root = { lift(0, 0), lift(0.25, 0.12), lift(0.5, 0) },
	},
}
C.stageWave = { -- the fakes on the stage: a big overhead wave, the weight rolling side to side
	dur = 1.2,
	loop = true,
	joints = {
		RightShoulder = {
			K(0, 20, 0, 135),
			K(0.3, 20, 0, 165),
			K(0.6, 20, 0, 135),
			K(0.9, 20, 0, 165),
			K(1.2, 20, 0, 135),
		},
		RightElbow = { K(0, 40), K(0.3, 15), K(0.6, 40), K(0.9, 15), K(1.2, 40) },
		LeftShoulder = hold(8, 0, -14),
		LeftElbow = hold(20),
		Neck = { K(0, 6, -8), K(0.6, 6, 8), K(1.2, 6, -8) },
		Waist = { K(0, 0, 0, -5), K(0.6, 0, 0, 5), K(1.2, 0, 0, -5) },
	},
}
C.present = { -- Silas Crane presenting his heroes: an open hand swept toward the fakes and back
	dur = 3.0,
	loop = true,
	joints = {
		RightShoulder = { K(0, 55, 0, 30), K(1.2, 80, 0, 60), K(2.0, 80, 0, 60), K(3.0, 55, 0, 30) },
		RightElbow = { K(0, 30), K(1.2, 8), K(2.0, 8), K(3.0, 30) },
		LeftShoulder = { K(0, 30, 0, -10), K(1.5, 40, 0, -14), K(3.0, 30, 0, -10) },
		LeftElbow = hold(70),
		Neck = { K(0, 4, -10), K(1.2, 6, 18), K(2.0, 6, 18), K(3.0, 4, -10) },
		Waist = { K(0, 0, -4), K(1.2, 0, 8), K(2.0, 0, 8), K(3.0, 0, -4) },
	},
}
C.gasp = { -- the scan stops on the hero: hands up to the chest, leaning back, a nervous tremble
	dur = 0.4,
	loop = true,
	joints = {
		RightShoulder = { K(0, 72, 0, -18), K(0.2, 76, 0, -20), K(0.4, 72, 0, -18) },
		LeftShoulder = { K(0, 72, 0, 18), K(0.2, 76, 0, 20), K(0.4, 72, 0, 18) },
		RightElbow = hold(118),
		LeftElbow = hold(118),
		Waist = hold(9),
		Neck = hold(-6),
	},
}
-- who plays what in the Ceremony (PrologueFx): the crowd picks a cheer by weight (seeded per person), the fakes
-- wave, Crane presents; on the scan everyone gasps toward the hero; the run is HeroAnim runFast
NpcAnim.crowd = {
	-- (first-30 polish 2026-11-23) plus a captured cheer (CMU 80_43 "happy", looped seamlessly, both hands)
	cheer = {
		{ "cheer", 2 },
		{ "cheerPump", 2 },
		{ "clap", 2 },
		{ "mocapCrowdHappy", 2 },
		{ "mocapCrowdHappy2", 2 },
	},
	stage = "stageWave",
	crane = "present",
	craneTalk = "mocapTalk", -- (Lane B 2026-11-23) his ceremony speech: captured conversation gestures (CMU 18_08)
	scan = "gasp",
	-- (first-30 polish round 2) the stage between its moments: arms folded, weight shifting; (Lane B 2026-11-23)
	-- now the captured fold with its head turns (CMU 137_28 "Normal Wait"), looped seamlessly
	waiting = "mocapWaitFold",
	blend = 0.25, -- seconds a crowd member crossfades from one clip to the next
}

-- what each kind of person does when idle (picked by weight) and when a hero comes close
-- ------------------------------------------------------------------ motion capture (EL 213, Lane B 2026-11-22)
-- Real captured gestures (Shared.NpcMocap, generated by art/anims/mocap.py from CMU motion capture): the wave,
-- the talk and the shrug of the givers, helpers and citizens. The hand-keyed clips above stay for the rest.
local Mocap = if script then require((script :: any).Parent.NpcMocap) else (require :: any)("./NpcMocap")
for name, clip in Mocap :: any do
	C[name] = clip :: Clip
end
-- the keyed emotes the capture library has no motion for (Shared.EmoteMotion, EL 214)
local EmoteMotion = if script
	then require((script :: any).Parent.EmoteMotion)
	else (require :: any)("./EmoteMotion")
for name, clip in EmoteMotion.CLIPS :: any do
	C[name] = clip :: Clip
end

-- (Lane B polish 2026-11-23) motion-captured walking and running for the whole body (Shared.NpcGait, generated by
-- art/anims/loco.py): looped gait cycles the prologue's crowd and the city's citizens move on
local Loco = if script then require((script :: any).Parent.NpcGait) else (require :: any)("./NpcGait")
for name, clip in Loco :: any do
	C[name] = clip :: Clip
end

-- A gait for a body moving at `speed` studs a second: the clip (a walk under `jog`, a jog under `run`, else the run)
-- and how fast its cycle plays so the feet keep up with the ground (clamped so a sprint never blurs). Returns the
-- clip's name and its time at `t` (with the body's own phase).
function NpcAnim.gait(speed: number, t: number, phase: number?): (string, number)
	local name, rate = NpcAnim.gaitRate(speed)
	return name, (t * rate + (phase or 0)) * (C[name] :: any).dur
end

-- The gait clip for a speed and its cycles a second (a body whose speed changes adds dt x rate to its own cycle
-- count, so its legs never jump)
function NpcAnim.gaitRate(speed: number): (string, number)
	local G = NpcAnim.GAIT
	local name = if speed < G.jog then "mocapWalk" elseif speed < G.run then "mocapJog" else "mocapRun"
	return name, math.clamp(speed * G.stride[name], G.minRate, G.maxRate)
end
-- stride: cycles a second per stud a second of ground speed (a blocky body's steps, tuned by eye: Claude's numbers)
NpcAnim.GAIT = {
	jog = 9,
	run = 15,
	minRate = 0.5,
	maxRate = 2.2,
	stride = { mocapWalk = 0.14, mocapJog = 0.11, mocapRun = 0.085 },
}

local PEOPLE: any = {
	giver = {
		-- (Lane B 2026-11-23) the captured fold and look round (CMU 137_28) beside the keyed ones, for variety
		idle = {
			{ "armsCrossed", 2 },
			{ "mocapArmsFold", 2 },
			{ "lookAround", 1 },
			{ "mocapLookAround", 2 },
			{ "checkTime", 1 },
			{ "mocapShrug", 1 },
		},
		near = "mocapWave", -- a hero comes within nearRange: a wave once
		talk = "mocapTalk", -- and keeps talking while one stands within talkRange
		far = "beckon", -- a hero in sight but not yet near: a beckon now and then
	},
	helper = {
		idle = {
			{ "lookAround", 1 },
			{ "mocapLookAround", 2 },
			{ "point", 1 },
			{ "mocapPoint", 1 }, -- (Lane B 2026-11-23) a captured point down the street (CMU 13_27)
			{ "mocapShrug2", 1 },
			{ "mocapArmsFold", 1 },
		},
		near = "mocapWaveBig",
		talk = "mocapTalk2",
		far = "point",
	},
	citizen = {
		idle = {
			{ "lookAround", 1 },
			{ "mocapLookAround", 2 },
			{ "mocapArmsFold", 1 },
			{ "checkTime", 1 },
			{ "mocapPhone", 1 }, -- (Lane B 2026-11-23) a captured phone call (CMU 79_36)
			{ "mocapTalk", 1 },
			{ "mocapTalk2", 1 },
			{ "mocapShrug", 1 },
			{ "point", 1 },
			{ "mocapPoint", 1 },
		},
	},
}
NpcAnim.PEOPLE = PEOPLE :: { [string]: any }
NpcAnim.people = {
	nearRange = 18, -- a hero this close gets the wave
	talkRange = 10, -- and this close the talk
	farRange = 45, -- a hero this close (but not near) gets a beckon now and then
	every = { 4, 9 }, -- seconds between idle gestures
	fade = 0.3, -- seconds a gesture fades in and out
}

-- a seeded pick from a weighted list ({ { name, weight } }), r in [0, 1)
function NpcAnim.pick(list: { { any } }, r: number): string
	local total = 0
	for _, e in list do
		total += e[2]
	end
	local at = r * total
	for _, e in list do
		at -= e[2]
		if at < 0 then
			return e[1]
		end
	end
	return list[#list][1]
end

-- the gesture a person of `kind` wants now. d: the nearest hero's distance; greeted: they already waved at
-- that hero; r: a seeded number for the idle pick. Returns the clip and whether it is held (a loop while the
-- hero stays)
function NpcAnim.gesture(kind: string, d: number, greeted: boolean, r: number): (string, boolean)
	local P = NpcAnim.PEOPLE[kind] or NpcAnim.PEOPLE.citizen
	local G = NpcAnim.people
	if P.talk and d <= G.talkRange and greeted then
		return P.talk, true
	end
	if P.near and d <= G.nearRange and not greeted then
		return P.near, false
	end
	if P.far and d <= G.farRange and d > G.nearRange and r < 0.5 then
		return P.far, false
	end
	return NpcAnim.pick(P.idle, r), false
end

-- how much of a one-shot shows at time t (fades in and out over `fade`)
function NpcAnim.weight(t: number, dur: number, fade: number, loop: boolean?): number
	if t < 0 then
		return 0
	end
	local fin = math.min(1, t / fade)
	if loop then
		return fin
	end
	if t >= dur then
		return 0
	end
	return math.clamp(math.min(fin, (dur - t) / fade), 0, 1)
end

-- a clip's joint angles at t: { joint = { rx, ry, rz, py } } (written into `out`, reused per robot)
function NpcAnim.sample(name: string, t: number, out: { [string]: { number } }?): { [string]: { number } }
	local clip = C[name]
	local o = out or {}
	if out then
		table.clear(out)
	end
	if not clip then
		return o
	end
	for joint, keys in clip.joints do
		o[joint] = HeroAnim.sampleKeys(keys, t, clip.dur, clip.loop)
	end
	return o
end

-- ------------------------------------------------------------------ people: the living stand (gaps128)
-- nate (2026-12-19): "npcs in capeline kinda just floating ... at least give them believable idle poses" ("i mean
-- quest givers"). Between gestures a giver stood in the rig's bind pose: legs locked straight, arms pinned to the
-- sides, nothing moving. stand(seed, t) is the layer under every gesture: one of four stances picked by the
-- person's seed, held the way people stand (the weight on one leg with the other knee soft, or square), the
-- arms easy and a little out from the body, breathing in the chest and shoulders, a slow sway, the head
-- drifting as they look about, and now and then the weight moving over to the other leg and back. Rates and
-- sizes differ a little per seed so a row of givers never moves in step. Degrees (x, y, z) per joint as the
-- clips use them (Shoulder x forward, z out, positive to the right; Elbow x bends; Knee x negative bends; Neck
-- y turns); `lift` (studs, Root only) the small drop of a bent knee.
NpcAnim.STANCES = { "weightRight", "weightLeft", "clasped", "easy" }

local TAU = math.pi * 2
local function wave(t: number, period: number, phase: number): number
	return math.sin(t * TAU / period + phase)
end
local function smooth01(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- the stance a seed (0 to 1) picks
function NpcAnim.stance(seed: number): string
	return NpcAnim.STANCES[math.floor(seed * 4 + 1e-9) % 4 + 1]
end

function NpcAnim.stand(seed: number, t: number, out: { [string]: { number } }?): { [string]: { number } }
	local o = out or {}
	if out then
		table.clear(out)
	end
	local kind = NpcAnim.stance(seed)
	local s2 = (seed * 7.31) % 1 -- a second number from the seed for rates and sizes
	local breath = wave(t, 3.4 + s2 * 1.6, seed * 9) -- -1 (out) to 1 (in)
	local sway = wave(t, 7 + s2 * 5, seed * 5)
	-- the head looks about: two slow waves so it never repeats in an obvious loop
	local look = 0.65 * wave(t, 11 + s2 * 6, seed * 13) + 0.35 * wave(t, 4.7 + seed * 2, s2 * 7)
	local nod = wave(t, 6.3 + s2 * 3, seed * 3)
	-- weight: +1 all on the right leg, -1 all on the left, 0 square. A hip stance moves over to the other leg
	-- for a while every 14 to 24 s (a smooth 1.4 s shift each way), then back
	local w = 0
	if kind == "weightRight" or kind == "weightLeft" then
		local home = if kind == "weightRight" then 1 else -1
		local cycle = 14 + s2 * 10
		local at = (t + seed * cycle) % cycle
		local away = smooth01(at / 1.4) * (1 - smooth01((at - 5.5) / 1.4)) -- 5.5 s on the other leg
		w = home * (1 - 2 * away)
	end
	local bendR = math.max(0, -w) -- the free leg's knee softens
	local bendL = math.max(0, w)
	local tilt = 3 * w -- the hip drops on the free leg's side (Root roll), legs kept upright under it
	o.Root = { 0, 0, tilt + 0.6 * sway }
	o.Waist = { 1.2 * breath, 3 * look, -0.7 * tilt - 0.4 * sway } -- the chest stays upright over the tilted hips
	o.Neck = { -2 + 2.5 * nod, 16 * look, -1.5 * w }
	o.RightHip = { 7 * bendR, 6 * bendR, -tilt }
	o.LeftHip = { 7 * bendL, -6 * bendL, -tilt }
	o.RightKnee = { -2 - 18 * bendR }
	o.LeftKnee = { -2 - 18 * bendL }
	o.RightAnkle = { 2 + 11 * bendR }
	o.LeftAnkle = { 2 + 11 * bendL }
	-- (gaps129, nate on Dex: "no arms stuck out") arms hang close at the sides, lifting a hair as they breathe in
	local spread = 1.5 + 0.8 * s2 + 0.5 * breath
	if kind == "clasped" then
		-- hands loosely together in front at the belt: the upper arms forward a little and turned in, the
		-- forearms across
		o.RightShoulder = { 18 + 0.8 * breath, 24, 3 }
		o.LeftShoulder = { 18 + 0.8 * breath, -24, -3 }
		o.RightElbow = { 52 }
		o.LeftElbow = { 52 }
		o.RightWrist = { 0, 10, 0 }
		o.LeftWrist = { 0, -10, 0 }
	elseif kind == "easy" then
		-- arms hanging easy, one a touch forward, elbows soft
		o.RightShoulder = { 4 + 2 * sway, 0, spread }
		o.LeftShoulder = { -2 - 2 * sway, 0, -spread }
		o.RightElbow = { 10 }
		o.LeftElbow = { 7 }
		o.RightWrist = { 0, -8, 0 }
		o.LeftWrist = { 0, 8, 0 }
	else
		-- weight on one leg: the arm on the standing side hangs a little back, the other a little forward
		local side = if w >= 0 then 1 else -1
		o.RightShoulder = { -3 * side + 1.5 * sway, 0, spread }
		o.LeftShoulder = { 3 * side - 1.5 * sway, 0, -spread }
		o.RightElbow = { 8 + 4 * math.max(0, -side) }
		o.LeftElbow = { 8 + 4 * math.max(0, side) }
		o.RightWrist = { 0, -6, 0 }
		o.LeftWrist = { 0, 6, 0 }
	end
	return o
end

return NpcAnim
