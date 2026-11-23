--!strict
-- art/anims/bake.luau: bakes one Shared.HeroAnim clip into keyframes for a Roblox KeyframeSequence (Everything Left 204,
-- 205, 206, 2026-11-23). art/anims/export.luau writes the .rbxm files from it, tests/anim_ids_test.luau checks it.
-- The code clips are a few hand-set keys eased by smoothstep; baked at 30 frames a second they get a polish pass so
-- they read as animation and not as poses sliding between each other:
-- * anticipation and overshoot: an unsharp mask on every angle (the curve plus a share of itself minus its blur), so
--   a joint dips the other way before a big move and runs past its target before it settles;
-- * follow-through and overlap: the wrists, elbows and head trail the joints that drive them by a frame or two;
-- * life on held poses: a joint the clip holds still (one key) breathes: the chest rises, the head counters, the
--   shoulders and elbows ease, on whole cycles of a looping clip so the loop seam stays clean, faded in on a one-shot.
-- Two-handed copies ("@" in the name: the off hand is solved onto the weapon) and the grabbed-robot swings keep their
-- arms exactly as solved (only the chest and head are polished), so the hands never slide off the grip.
-- PLACEHOLDER ANIMATION: the motion is still the code clips' keys polished by maths, not keyed by an animator.
-- Pure: no Roblox types.

local Bake = {}

Bake.fps = 30
Bake.sharpen = 0.4 -- a one-shot's unsharp share (anticipation and overshoot)
Bake.sharpenLoop = 0.22 -- a loop's (gentler: travel poses repeat)
Bake.sigma = 2.2 -- the blur's width in frames
Bake.maxPush = 14 -- degrees the polish may move a joint from the code pose at most
Bake.LAG = { -- frames each joint trails its driver (follow-through)
	RightWrist = 2,
	LeftWrist = 2,
	RightElbow = 1,
	LeftElbow = 1,
	Neck = 2,
} :: { [string]: number }
-- breathing on held joints: { channel (1 rx, 2 ry, 3 rz), degrees, phase }; z flips for the left side
Bake.BREATH = {
	Waist = { 1, 1.4, 0 },
	Neck = { 1, -0.9, 0.7 },
	RightShoulder = { 3, 1.6, 1.3 },
	LeftShoulder = { 3, -1.6, 1.3 },
	RightElbow = { 1, 2.2, 1.9 },
	LeftElbow = { 1, 2.2, 2.1 },
} :: { [string]: { number } }
Bake.breathPeriod = 2.4 -- seconds a breath

export type Frame = { t: number, joints: { [string]: { number } } }
export type Baked = { name: string, dur: number, loop: boolean, frames: { Frame }, joints: { string } }

-- true when the clip's arms are an IK solve that must stay exact
function Bake.armsLocked(HeroAnim: any, name: string): boolean
	if string.find(name, "@", 1, true) then
		return true
	end
	for _, n in HeroAnim.ROBOT_SWINGS or {} do
		if n == name then
			return true
		end
	end
	return false
end

local function gauss(sigma: number): ({ number }, number)
	local r = math.ceil(sigma * 3)
	local w = {}
	local sum = 0
	for i = -r, r do
		local v = math.exp(-(i * i) / (2 * sigma * sigma))
		w[i + r + 1] = v
		sum += v
	end
	for i = 1, #w do
		w[i] /= sum
	end
	return w, r
end

-- index i (1-based) into a series of n frames: wrapped on a loop (the last frame is the first again), clamped else
local function at(series: { number }, i: number, loop: boolean): number
	local n = #series
	if loop then
		local m = n - 1 -- distinct frames (frame n repeats frame 1)
		return series[((i - 1) % m) + 1]
	end
	return series[math.clamp(i, 1, n)]
end

local function sharpen(
	series: { number },
	loop: boolean,
	amount: number,
	sigma: number,
	cap: number
): { number }
	local w, r = gauss(sigma)
	local out = {}
	for i = 1, #series do
		local b = 0
		for k = -r, r do
			b += w[k + r + 1] * at(series, i + k, loop)
		end
		local push = math.clamp((series[i] - b) * amount, -cap, cap)
		out[i] = series[i] + push
	end
	if loop then
		out[#out] = out[1]
	end
	return out
end

local function delay(series: { number }, d: number, loop: boolean): { number }
	if d <= 0 then
		return series
	end
	local out = {}
	for i = 1, #series do
		out[i] = at(series, i - d, loop)
	end
	if loop then
		out[#out] = out[1]
	end
	return out
end

-- bake a clip: frames at Bake.fps (the last on the clip's end), each joint's { rx, ry, rz, py }
function Bake.clip(HeroAnim: any, name: string, keyed: { string }?): Baked
	local clip = HeroAnim.CLIPS[name]
	assert(clip, "no clip " .. name)
	local dur = math.max(clip.dur, 1 / Bake.fps)
	local loop = clip.loop == true
	local n = math.max(1, math.floor(dur * Bake.fps + 0.5))
	local joints: { string } = keyed or {}
	if not keyed then
		for j in clip.joints do
			table.insert(joints, j)
		end
		table.sort(joints)
	end
	local locked = Bake.armsLocked(HeroAnim, name)
	-- series[joint][channel][frame]
	local series: { [string]: { { number } } } = {}
	for _, j in joints do
		local keys = clip.joints[j]
		local ch = { {}, {}, {}, {} }
		for i = 0, n do
			local a = HeroAnim.sampleKeys(keys, dur * i / n, dur, loop)
			for c = 1, 4 do
				ch[c][i + 1] = a[c]
			end
		end
		local polish = not locked or j == "Waist" or j == "Neck"
		if polish then
			local amount = if loop then Bake.sharpenLoop else Bake.sharpen
			for c = 1, 3 do
				ch[c] = sharpen(ch[c], loop, amount, Bake.sigma, Bake.maxPush)
				ch[c] = delay(ch[c], Bake.LAG[j] or 0, loop)
			end
			-- breathing on a joint the clip holds still
			local br = Bake.BREATH[j]
			if br and #keys == 1 and dur >= 0.5 then
				local cycles = if loop then math.max(1, math.floor(dur / Bake.breathPeriod + 0.5)) else 0
				local c = br[1]
				for i = 0, n do
					local t = dur * i / n
					local wave
					if loop then
						wave = math.sin(2 * math.pi * cycles * t / dur + br[3]) - math.sin(br[3]) -- starts from the code pose
					else
						local env = math.min(1, t / 0.35) * math.min(1, (dur - t) / 0.2)
						wave = env * math.sin(2 * math.pi * t / Bake.breathPeriod + br[3])
					end
					ch[c][i + 1] += br[2] * wave
				end
				if loop then
					ch[c][n + 1] = ch[c][1]
				end
			end
		end
		series[j] = ch
	end
	local frames: { Frame } = {}
	for i = 0, n do
		local f: Frame = { t = dur * i / n, joints = {} }
		for _, j in joints do
			local ch = series[j]
			f.joints[j] = { ch[1][i + 1], ch[2][i + 1], ch[3][i + 1], ch[4][i + 1] }
		end
		frames[i + 1] = f
	end
	return { name = name, dur = dur, loop = loop, frames = frames, joints = joints }
end

-- a cheap signature of the baked numbers (the uploader re-uploads a clip only when it changes)
function Bake.signature(b: Baked): string
	local h = 2166136261
	local function mix(x: number)
		local v = math.floor(x * 100 + 0.5) % 4294967296
		h = bit32.bxor(h, v)
		h = (h * 16777619) % 4294967296
	end
	mix(b.dur)
	mix(if b.loop then 1 else 0)
	for _, f in b.frames do
		for _, j in b.joints do
			local a = f.joints[j]
			mix(#j)
			for c = 1, 4 do
				mix(a[c])
			end
		end
	end
	return string.format("%08x", h)
end

-- the file name of a clip's export ("@" kept: Roblox and the file system both take it)
function Bake.fileName(name: string): string
	return name .. ".rbxm"
end

return Bake
