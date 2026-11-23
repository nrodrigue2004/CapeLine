--!strict
-- EmoteMotion (EL 214, Lane B 2026-11-23): the emotes the motion-capture library has nothing for (salutes, thumbs
-- up, Power Up, Cape Swish, Team Huddle, Comic Pose, Spotlight Spin) as keyed motion instead of a held pose. Each
-- clip starts from rest, snaps into its Shared.EmotePoses pose with a small overshoot and then keeps moving (a
-- tremor, pumps, a sweep, a breath, a turn) for the emote's time; EmoteFx samples it like the captured ones
-- (EmotePoses.MOTION) and tweens the joints back after. Angles are the poses' own: joint -> { x, y, z } degrees on
-- C0. Pure data: Lune runs it. NpcAnim adds the clips to its set.

local EmotePoses = if script
	then require((script :: any).Parent.EmotePoses)
	else (require :: any)("./EmotePoses")

local EmoteMotion = {}

local DUR = 2.4 -- Config.Shop.emoteTime
local STEP = 1 / 30
local TAU = math.pi * 2

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function ease(x: number): number
	x = clamp01(x)
	return x * x * (3 - 2 * x)
end

-- into the pose over `rise` seconds with a little overshoot, then held at 1
local function intro(t: number, rise: number): number
	if t >= rise then
		return 1
	end
	local x = t / rise
	local c = 1.7
	return 1 + (c + 1) * (x - 1) ^ 3 + c * (x - 1) ^ 2
end

-- a bump that rises and falls around `at` over `width` seconds
local function bump(t: number, at: number, width: number): number
	local x = (t - at) / width
	if x <= -1 or x >= 1 then
		return 0
	end
	return 0.5 + 0.5 * math.cos(x * math.pi)
end

-- a pump: half-sine beats at `hz` from `from` on
local function pump(t: number, from: number, hz: number): number
	if t < from then
		return 0
	end
	return math.max(0, math.sin(TAU * hz * (t - from)))
end

type Extra = { [string]: { number } }

-- each emote's motion on top of its pose (degrees added per joint at time t); `rise` the snap's seconds
local RECIPES: {
	[number]: {
		name: string,
		rise: number,
		extra: (t: number) -> Extra,
		scale: ((t: number) -> { [string]: number })?,
	},
} =
	{
		[1] = { -- Salute: the hand snaps up, a soldier's tremor, one nod
			name = "emoteSalute",
			rise = 0.22,
			extra = function(t)
				local nod = bump(t, 0.7, 0.3)
				return {
					RightShoulder = { 0, 0, math.sin(t * 21) * 1.2 * clamp01(t - 0.3) },
					Neck = { -8 * nod, 0, 0 },
					Waist = { 3 * bump(t, 0.2, 0.2), 0, 0 },
				}
			end,
		},
		[12] = { -- Sharp Salute: faster and crisper, the chin up, a heel-click bob
			name = "emoteSharpSalute",
			rise = 0.14,
			extra = function(t)
				return {
					RightShoulder = { 0, 0, math.sin(t * 25) * 0.8 * clamp01(t - 0.25) },
					Neck = { 6 * bump(t, 0.55, 0.25), 0, 0 },
					Waist = { -4 * bump(t, 0.16, 0.14), 0, 0 },
				}
			end,
		},
		[4] = { -- Thumbs Up: the thumb pushed forward in two pumps, the head tilting with it
			name = "emoteThumbsUp",
			rise = 0.2,
			extra = function(t)
				local p = if t < 1.6 then pump(t, 0.35, 1.6) else 0
				return {
					RightShoulder = { 14 * p, 0, 0 },
					RightElbow = { -18 * p, 0, 0 },
					Neck = { 0, 0, 8 * ease((t - 0.3) / 0.4) },
				}
			end,
		},
		[16] = { -- Double Thumbs Up: both arms pump, the head bobs
			name = "emoteDoubleThumbs",
			rise = 0.2,
			extra = function(t)
				local p = if t < 1.7 then pump(t, 0.3, 1.8) else 0
				return {
					RightElbow = { 0, 0, 16 * p },
					LeftElbow = { 0, 0, -16 * p },
					Neck = { -6 * p, 0, 0 },
				}
			end,
		},
		[8] = { -- Power Up: sinking into the crouch, fists shaking with the charge, then the chest thrown up
			name = "emotePowerUp",
			rise = 0.3,
			extra = function(t)
				local charge = clamp01((t - 0.3) / 1.3)
				local shake = math.sin(t * 34) * 4 * charge * (1 - ease((t - 1.7) / 0.2))
				local burst = ease((t - 1.75) / 0.25)
				return {
					RightKnee = { -12 * charge + 25 * burst, 0, 0 },
					LeftKnee = { -12 * charge + 25 * burst, 0, 0 },
					Waist = { -6 * charge + 25 * burst, 0, 0 },
					RightShoulder = { shake - 30 * burst, 0, 70 * burst },
					LeftShoulder = { -shake - 30 * burst, 0, -70 * burst },
					Neck = { -8 * charge + 22 * burst, 0, 0 },
				}
			end,
		},
		[10] = { -- Cape Swish: wound the other way first, then the whole body sweeps round and settles
			name = "emoteCapeSwish",
			rise = 0.15,
			extra = function(t)
				local sweep = ease((t - 0.15) / 0.55)
				return {
					Waist = { 0, -95 * (1 - sweep), 0 },
					RightShoulder = { 0, 0, -60 * (1 - sweep) },
					Neck = { 0, 15 * (1 - sweep) - 8 * bump(t, 0.9, 0.3), 0 },
				}
			end,
		},
		[17] = { -- Team Huddle: leaning in and breathing with the team, arms rocking round them
			name = "emoteHuddle",
			rise = 0.35,
			extra = function(t)
				local b = math.sin(TAU * 1.1 * t)
				return {
					Waist = { 4 * b, 0, 0 },
					Neck = { -4 * b, 0, 0 },
					RightShoulder = { 5 * b, 0, 0 },
					LeftShoulder = { 5 * b, 0, 0 },
				}
			end,
		},
		[18] = { -- Comic Pose: the fist punched up, then the chest swells and the head turns to the camera
			name = "emoteComicPose",
			rise = 0.18,
			extra = function(t)
				local b = math.sin(TAU * 0.8 * t)
				return {
					Waist = { -4 * bump(t, 0.18, 0.18), 4 * b, 0 },
					RightElbow = { 0, 0, 6 * b },
					Neck = { 5 * ease((t - 0.4) / 0.4), 12 * ease((t - 0.4) / 0.4), 0 },
				}
			end,
		},
		-- the landing poses (played on a big landing): the slam into the pose, the body still compressing from the
		-- fall for a beat, then the head lifting
		[20] = {
			name = "landSuper",
			rise = 0.08,
			extra = function(t)
				local dip = bump(t, 0.18, 0.22)
				return {
					Waist = { -10 * dip, 0, 0 },
					RightKnee = { -12 * dip, 0, 0 },
					LeftKnee = { -8 * dip, 0, 0 },
					Neck = { -15 * dip + 14 * ease((t - 0.8) / 0.5), 0, 0 },
				}
			end,
		},
		[21] = {
			name = "landKneel",
			rise = 0.08,
			extra = function(t)
				local dip = bump(t, 0.18, 0.22)
				return {
					Waist = { -10 * dip, 0, 0 },
					LeftKnee = { -10 * dip, 0, 0 },
					Neck = { -12 * dip + 12 * ease((t - 0.8) / 0.5), 0, 0 },
				}
			end,
		},
		[22] = {
			name = "landSpin",
			rise = 0.08,
			extra = function(t)
				local turn = ease(t / 0.5)
				return { Root = { 0, -180 * (1 - turn), 0 }, Waist = { -8 * bump(t, 0.15, 0.2), 0, 0 } }
			end,
		},
		[23] = {
			name = "landCrater",
			rise = 0.06,
			extra = function(t)
				local dip = bump(t, 0.15, 0.25)
				return { Waist = { -14 * dip, 0, 0 }, Neck = { -18 * dip + 16 * ease((t - 0.9) / 0.5), 0, 0 } }
			end,
		},
		[24] = {
			name = "landFloat",
			rise = 0.5,
			extra = function(t)
				local b = math.sin(TAU * 0.7 * t)
				return {
					RightShoulder = { 0, 0, 5 * b },
					LeftShoulder = { 0, 0, -5 * b },
					Neck = { 3 * b, 0, 0 },
				}
			end,
		},
		[25] = {
			name = "landSpotlight",
			rise = 0.08,
			extra = function(t)
				local dip = bump(t, 0.18, 0.22)
				return { Waist = { -8 * dip, 0, 0 }, Neck = { -10 * dip + 10 * ease((t - 0.7) / 0.5), 0, 0 } }
			end,
		},
		[19] = { -- Spotlight Spin: the half turn played out, the arms opening as the hero comes round
			name = "emoteSpotlightSpin",
			rise = 0.2,
			extra = function(t)
				local turn = ease((t - 0.05) / 0.85)
				return {
					Root = { 0, -180 * (1 - turn), 0 },
					RightShoulder = { 0, 0, -80 * (1 - turn) },
					LeftShoulder = { 0, 0, 80 * (1 - turn) },
					Neck = { 8 * bump(t, 1.1, 0.4), 0, 0 },
				}
			end,
		},
	}

-- one clip: the pose scaled in by the snap plus the recipe's motion, keyed every STEP (linear between keys)
local function build(id: number, recipe: any): any
	local pose = EmotePoses.POSES[id] or {}
	local names: { [string]: boolean } = {}
	for joint in pose do
		names[joint] = true
	end
	for joint in recipe.extra(0.5) do
		names[joint] = true
	end
	local joints: { [string]: { { number } } } = {}
	for joint in names do
		joints[joint] = {}
	end
	local n = math.floor(DUR / STEP + 0.5)
	for i = 0, n do
		local t = i * STEP
		local k = intro(t, recipe.rise)
		local extra = recipe.extra(t)
		for joint in names do
			local p = pose[joint] or { 0, 0, 0 }
			local e = extra[joint] or { 0, 0, 0 }
			table.insert(
				joints[joint],
				{ t, p[1] * k + e[1] * k, p[2] * k + e[2] * k, p[3] * k + e[3] * k, 0, 1 }
			)
		end
	end
	return { dur = DUR, joints = joints }
end

EmoteMotion.CLIPS = {} :: { [string]: any }
EmoteMotion.BY_ID = {} :: { [number]: string }
for id, recipe in RECIPES do
	EmoteMotion.CLIPS[recipe.name] = build(id, recipe)
	EmoteMotion.BY_ID[id] = recipe.name
end

return EmoteMotion
