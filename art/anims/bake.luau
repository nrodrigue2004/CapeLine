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
-- The weapon pass (Everything Left 199, 2026-11-23): every weapon's 4-hit combo and skills (Bake.weaponClips) get
-- action-game timing on top: the clip's strike (its fastest key span, found from the code curves) keeps its contact
-- time, but the hero coils on the wind-up pose first (anticipation: a hold and a small counter-twist), whips into the
-- contact accelerating (the code's smoothstep slows into it), holds the impact frame (the snap), carries past it
-- (follow-through: the swing runs on and the chest turns after it, then settles) and eases out (recovery). It is one
-- time warp for every joint (each frame is the code pose at an earlier or later moment: frame.src), so two-handed
-- copies keep both hands exactly on the grip; their coil and carry are on the chest and head only.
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
-- the weapon pass (Everything Left 199): the strike's timing and weight
Bake.WEAPON = {
	coil = 0.3, -- the share of the strike's span spent coiled on the wind-up pose before the whip
	strikePow = 1.8, -- the whip's ease-in (the pose fraction is x^pow: fastest at contact, not stopped)
	impact = 1 / 30, -- the contact frame held (the snap)
	recoverPow = 1.7, -- the recovery's ease-out (leaves the contact fast, settles slow)
	follow = 0.14, -- the follow-through: this share of the strike's swing carried past the contact
	followCap = 9, -- degrees at most
	followPeak = 0.05, -- seconds after the impact frame it peaks
	coilShare = 0.1, -- the counter-twist on the coil: this share of the swing the other way
	coilCap = 6, -- degrees at most
	coilLead = 0.12, -- seconds it builds before the whip
	sharpen = 0.25, -- the unsharp share on a weapon clip (the warp already shapes it)
	minSpan = 0.025, -- a strike shorter than this (seconds) or a clip shorter than minDur is left as it was
	minDur = 0.2,
	strikeBy = 0.7, -- the strike's fastest moment lies in this share of the clip (after it: the recovery)
	endRoom = 0.06, -- seconds the clip must have after the strike for the follow-through
	minSpeed = 200, -- degrees a second summed over the joints: slower is not a strike
}

export type Frame = { t: number, src: number?, joints: { [string]: { number } } }
export type Baked = {
	name: string,
	dur: number,
	loop: boolean,
	frames: { Frame },
	joints: { string },
	strike: { number }?,
}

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

-- the weapon clips the weapon pass shapes: every weapon's combo and skill moves (their two-handed copies too) and
-- the family and per-weapon combo fallbacks; looping clips never
local weaponCache: { [any]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any
function Bake.weaponClips(HeroAnim: any): { [string]: boolean }
	local have = weaponCache[HeroAnim]
	if have then
		return have
	end
	local out: { [string]: boolean } = {}
	weaponCache[HeroAnim] = out
	local function add(name: string?)
		local clip = name and HeroAnim.CLIPS[name]
		if clip and not clip.loop then
			out[name :: string] = true
		end
	end
	for _, m in HeroAnim.WEAPON_MOVES or {} do
		for _, c in m.combo do
			add(c)
		end
		for _, k in { "Z", "X", "C", "V" } do
			add(m[k])
		end
	end
	for _, f in HeroAnim.HOLD_CLIPS or {} do
		for _, c in f.combo do
			add(c)
		end
	end
	for _, list in HeroAnim.WEAPON_CLIPS or {} do
		for _, c in list do
			add(c)
		end
	end
	return out
end

-- a clip's strike: the span of its fastest move (summed angular speed over the keyed joints, from the code curves),
-- bounded by the speed's dips on either side; nil when the clip has no clear strike
function Bake.strike(HeroAnim: any, name: string, joints: { string }): (number?, number?, number)
	local clip = HeroAnim.CLIPS[name]
	local dur = clip.dur
	if clip.loop or dur < Bake.WEAPON.minDur then
		return nil, nil, 0
	end
	local n = math.max(8, math.floor(dur * 240))
	local prev: { [string]: { number } } = {}
	local speed: { number } = {}
	for i = 0, n do
		local t = dur * i / n
		local v = 0
		for _, j in joints do
			local a = HeroAnim.sampleKeys(clip.joints[j], t, dur, false)
			local p = prev[j]
			if p then
				for c = 1, 3 do
					local d = math.abs(a[c] - p[c])
					if d < 20 then -- a bigger step in 1/240 s is a solve's angle wrap, not a swing
						v += d * n / dur
					end
				end
			end
			prev[j] = a
		end
		speed[i + 1] = v -- speed[k] covers the step ending at frame k (speed[1] = 0)
	end
	-- the strike comes before the recovery: the last stretch (the return to rest) is never it
	local peak, at = 0, 1
	for k = 2, math.max(2, math.floor(#speed * Bake.WEAPON.strikeBy)) do
		if speed[k] > peak then
			peak, at = speed[k], k
		end
	end
	if peak < Bake.WEAPON.minSpeed then
		return nil, nil, peak
	end
	local floor = peak * 0.06
	local a = at
	while a > 2 and speed[a - 1] <= speed[a] + 1e-6 and speed[a - 1] > floor do
		a -= 1
	end
	local b = at
	while b < #speed and speed[b + 1] <= speed[b] + 1e-6 and speed[b + 1] > floor do
		b += 1
	end
	local ts, th = dur * (a - 2) / n, dur * (b - 1) / n
	ts = math.max(0, ts)
	if th - ts < Bake.WEAPON.minSpan or th > dur - Bake.WEAPON.endRoom then
		return nil, nil, peak
	end
	return ts, th, peak
end

local function smoothInv(p: number): number
	p = math.clamp(p, 0, 1)
	return 0.5 - math.sin(math.asin(1 - 2 * p) / 3)
end

-- the weapon pass's time warp: the code clip's time to sample at output time t (strike ts..th, clip length dur)
function Bake.warp(t: number, ts: number, th: number, dur: number): number
	local W = Bake.WEAPON
	local tc = ts + W.coil * (th - ts)
	local hit = math.min(dur, th + W.impact)
	if t >= dur then
		return dur
	elseif t <= ts then
		if ts <= 0 then
			return 0
		end
		local x = t / ts
		return ts * (1 - (1 - x) * (1 - x)) -- reach the wind-up early and hang on it
	elseif t <= tc then
		return ts -- coiled
	elseif t <= th then
		local x = (t - tc) / (th - tc)
		return ts + (th - ts) * smoothInv(x ^ W.strikePow) -- the whip: accelerating into the contact
	elseif t <= hit then
		return th -- the impact frame
	end
	local span = dur - hit
	if span <= 0 then
		return dur
	end
	local x = math.clamp((t - hit) / span, 0, 1)
	return th + (dur - th) * (1 - (1 - x) ^ W.recoverPow)
end

-- the weapon pass's added angles at output time t: the counter-twist building on the coil and released by the
-- whip, and the follow-through carried past the impact frame then settled. d: the strike's swing on a channel
function Bake.weight(t: number, ts: number, th: number, dur: number, d: number): number
	local W = Bake.WEAPON
	local tc = ts + W.coil * (th - ts)
	local hit = math.min(dur, th + W.impact)
	local coil = math.clamp(-d * W.coilShare, -W.coilCap, W.coilCap)
	local follow = math.clamp(d * W.follow, -W.followCap, W.followCap)
	if t <= tc then
		local x = math.clamp((t - (tc - W.coilLead)) / W.coilLead, 0, 1)
		return coil * x * x * (3 - 2 * x)
	elseif t <= th then
		local x = (t - tc) / (th - tc)
		return coil * (1 - x) * (1 - x)
	elseif t <= hit then
		return 0
	end
	local tau = (t - hit) / W.followPeak
	local fade = math.clamp((dur - t) / 0.1, 0, 1)
	return follow * tau * math.exp(1 - tau) * fade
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
	-- the weapon pass: a combo hit or a weapon skill with a clear strike samples the code clip through the warp
	local ts, th = nil, nil
	local weapon = not loop and (Bake.weaponClips(HeroAnim) :: any)[name] == true
	if weapon then
		ts, th = Bake.strike(HeroAnim, name, joints)
	end
	local src: { number } = {}
	for i = 0, n do
		local t = dur * i / n
		src[i + 1] = if ts and th then Bake.warp(t, ts, th, dur) else t
	end
	-- series[joint][channel][frame]
	local series: { [string]: { { number } } } = {}
	for _, j in joints do
		local keys = clip.joints[j]
		local ch = { {}, {}, {}, {} }
		for i = 0, n do
			local a = HeroAnim.sampleKeys(keys, src[i + 1], dur, loop)
			for c = 1, 4 do
				ch[c][i + 1] = a[c]
			end
		end
		local polish = not locked or j == "Waist" or j == "Neck"
		if polish then
			local amount = if loop then Bake.sharpenLoop elseif ts then Bake.WEAPON.sharpen else Bake.sharpen
			for c = 1, 3 do
				ch[c] = sharpen(ch[c], loop, amount, Bake.sigma, Bake.maxPush)
				ch[c] = delay(ch[c], Bake.LAG[j] or 0, loop)
			end
			-- the weapon pass's coil and follow-through, by the strike's swing on each channel
			if ts and th then
				local a0 = HeroAnim.sampleKeys(keys, ts, dur, false)
				local a1 = HeroAnim.sampleKeys(keys, th, dur, false)
				for c = 1, 3 do
					local d = a1[c] - a0[c]
					if math.abs(d) > 1e-3 then
						for i = 0, n do
							ch[c][i + 1] += Bake.weight(dur * i / n, ts, th, dur, d)
						end
					end
				end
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
		local f: Frame = { t = dur * i / n, src = src[i + 1], joints = {} }
		for _, j in joints do
			local ch = series[j]
			f.joints[j] = { ch[1][i + 1], ch[2][i + 1], ch[3][i + 1], ch[4][i + 1] }
		end
		frames[i + 1] = f
	end
	return {
		name = name,
		dur = dur,
		loop = loop,
		frames = frames,
		joints = joints,
		strike = if ts and th then { ts, th } else nil,
	}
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
