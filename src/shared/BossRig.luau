--!strict
-- BossRig: the bosses' joints as living chains (the joints pass, 2026-11-23, Everything Left 210: "segment models posed
-- by code. The joints are rigid, nothing bends, and there are no real clips"). Shared.BossPose keys each boss's clips;
-- this layers what keys alone cannot sell on top, every frame, as pure maths (Fx.BossAnim runs it on the device):
-- * chains: jaws, necks, tails, arms, the Leviathan's four-link neck and the Maw's five-link tail (art/blender/
--   bosses.py splits those meshes into links), the Drizzle's pumps and umbrella, the Queen's shell wings. A clip's
--   turn of a chain's first link is shared down its links (`spread`) so a neck curves in an S and a tail curls instead
--   of swinging from one hinge, and a travelling idle wave (`wave`) swishes a tail and sways a neck;
-- * follow-through and spring lag: every link is a damped spring chasing its parents' turn, so when a body stops the
--   arms, jaw and tail carry on and settle; hanging links (`hang`) swing when the body drops;
-- * weight shifts on steps: a walking boss rolls onto the planted leg, shifts its hips over it and dips at each
--   footfall (`step`), its chest counter-rolling to keep the head level;
-- * anticipation and recoil on every telegraph: it sinks into the wind-up until the anticipation peak, rises into the
--   strike and takes a recoil kick (`recoil`) at the hit, the chains whipping after it;
-- * hit reactions: a hit bends the segment it lands on away from the blow (lever x push), a share passed to its
--   parent and children (`hit`);
-- * the defeat folds the chains link by link (`fold`, `foldGap` apart) and the springs go slack;
-- * idle breathing: a chest swell the chains follow a beat late.
-- Draw only: BossSim's hit boxes, shapes and times never change; every offset is clamped (`max`) so a link moves a
-- few degrees, never studs. The budget (Config.Cinema.boss.rig by preset): `links` springs a chain, `springs` a boss,
-- sub-steps of `step` s; links past the budget follow rigidly (they still curve, wave and fold).
-- PLACEHOLDER ANIMATION: hand-tuned code motion over the hand-keyed BossPose clips until authored animations exist.
-- Pure: no Roblox types, so Lune tests it.

local BossRig = {}

export type V3 = { number } -- { x, y, z }; rotations are degrees about the boss's x, y, z (BossPose's rx, ry, rz)
export type Vec = { number } -- BossPose's { rx, ry, rz, px, py, pz }
export type Pose = { [string]: Vec }
export type Chain = {
	name: string,
	links: { string },
	k: number, -- spring stiffness (per s^2): high is stiff and quick, low is loose and laggy
	damp: number, -- damping ratio (1 settles without overshoot, under 1 overshoots: follow-through)
	max: number, -- the most a link lags or bends (degrees)
	spread: { number }?, -- the first link's clip turn shared down its links (sums to 1)
	wave: { axis: number, amp: number, rate: number, lag: number }?, -- idle wave: axis 1..3, degrees, rad/s, rad a link
	fold: { V3 }?, -- the defeat's extra turn per link (degrees)
	hang: number?, -- how far a link swings (rx) as the boss rises or drops (a jaw, a tail, a cable)
}
export type Profile = {
	chains: { Chain },
	solo: { k: number, damp: number, max: number }, -- every other segment: stiff, only hits and recoils bend it
	breath: { amp: number, rate: number, lift: number }, -- the chest's swell (degrees), breaths a second, Root studs
	step: { roll: number, shift: number, dip: number }?, -- the weight shift on a walk: degrees, studs, studs
	windup: { crouch: number, rise: number, lean: number }, -- Root studs down to the peak and up at the strike, Body deg
	recoil: { [string]: V3 }, -- deg/s kicked into these segments' springs at the strike
	hit: { deg: number, up: number, down: number }, -- deg/s for a full hit; the share its parent and children feel
	foldGap: number, -- seconds between links folding in the defeat
	still: { [string]: boolean }?, -- segments that never take an offset (spinning machinery)
}
export type Budget = { links: number, springs: number, step: number, subs: number? }
-- s: the spring's turn chasing d (its parents' turn), v its speed; primed once it started at its target
export type Spring = {
	s: V3,
	v: V3,
	d: V3,
	k: number,
	c: number,
	max: number,
	sim: boolean,
	hitAt: number,
	primed: boolean,
}
export type Ctx = {
	t: number, -- the boss's clock (s)
	phase: number, -- 1..3
	busy: boolean, -- an attack or a one-shot is playing (the idle wave and breath ease off)
	walkW: number, -- 0..1 how much it walks
	walkU: number, -- 0..1 through the walk cycle (0 and 0.5 are footfalls; the left leg plants on the first half)
	windU: number?, -- 0..1 through an attack's warning (nil when none)
	peak: number?, -- 0..1 the wind-up's anticipation peak
	recoverT: number?, -- seconds since the strike (nil before it)
	deadT: number?, -- seconds since the defeat began
}
export type State = {
	id: string,
	profile: Profile,
	order: { string }, -- the rig's segments, parents first
	parent: { [string]: string },
	pivot: { [string]: V3 },
	centre: { [string]: V3 },
	children: { [string]: { string } },
	springs: { [string]: Spring },
	chainOf: { [string]: { chain: Chain, index: number } },
	budget: Budget,
	clock: number,
	lastRoot: number?, -- the Root's height last step (for `hang`)
	struck: boolean, -- the recoil already kicked for this strike
}

BossRig.REST_GAP = 1e-3

local function v3(x: number?, y: number?, z: number?): V3
	return { x or 0, y or 0, z or 0 }
end

---------------------------------------------------------------------------
-- The profiles: one a boss (Config.Boss ids). Names match Config.BossArt rig segments.
---------------------------------------------------------------------------

-- the two titans' shared body plan (Rustjaw, the War-Frame, the Quarry Titan): heavy arms that swing through, a head
-- that lags the chest, legs stiff so the feet stay planted
local function titan(jaw: boolean, heavy: number): Profile
	local chains: { Chain } = {
		{
			name = "armL",
			links = { "ArmL", "ForeL" },
			k = 70 / heavy,
			damp = 0.55,
			max = 10,
			fold = { v3(-18, 0, -6), v3(26) },
			hang = 1.2,
		},
		{
			name = "armR",
			links = { "ArmR", "ForeR" },
			k = 70 / heavy,
			damp = 0.55,
			max = 10,
			fold = { v3(-18, 0, 6), v3(26) },
			hang = 1.2,
		},
		{
			name = "head",
			links = if jaw then { "Head", "Jaw" } else { "Head" },
			k = 110 / heavy,
			damp = 0.5,
			max = 9,
			fold = if jaw then { v3(-24, 8), v3(22) } else { v3(-24, 8) },
			hang = 1.6,
		},
	}
	return {
		chains = chains,
		solo = { k = 260, damp = 0.6, max = 5 },
		breath = { amp = 1.1, rate = 0.28, lift = 0.35 },
		step = { roll = 2.2, shift = 1.1, dip = 0.9 },
		windup = { crouch = 1.4, rise = 0.6, lean = 2.5 },
		recoil = { Body = v3(-55), Head = v3(-70), ArmL = v3(40), ArmR = v3(40) },
		hit = { deg = 90, up = 0.45, down = 0.6 },
		foldGap = 0.12,
	}
end

BossRig.PROFILES = {
	RustjawPrime = titan(true, 1.25),
	NullWarFrame = titan(false, 1),
	QuarryTitan = titan(false, 1.4),
	-- the Light Eater: a loose five-link tail that curls and swishes, a snapping jaw, a head that weaves
	LumenMaw = {
		chains = {
			{
				name = "tail",
				links = { "Tail", "Tail2", "Tail3", "Tail4", "Tail5" },
				k = 36,
				damp = 0.42,
				max = 14,
				spread = { 0.32, 0.22, 0.18, 0.15, 0.13 },
				wave = { axis = 2, amp = 4.5, rate = 2.1, lag = 0.7 },
				fold = { v3(-6, 8), v3(-4, 12), v3(-2, 14), v3(0, 16), v3(4, 18) },
				hang = 2.2,
			},
			{
				name = "head",
				links = { "Head", "Jaw" },
				k = 80,
				damp = 0.5,
				max = 10,
				fold = { v3(-22, 10), v3(30) },
				hang = 1.8,
			},
		},
		solo = { k = 200, damp = 0.55, max = 6 },
		breath = { amp = 1.4, rate = 0.36, lift = 0.4 },
		step = nil,
		windup = { crouch = 1.8, rise = 0.8, lean = 3 },
		recoil = { Body = v3(-50), Head = v3(-80), Tail3 = v3(40, 60) },
		hit = { deg = 110, up = 0.4, down = 0.7 },
		foldGap = 0.1,
	},
	-- the Deep Machine: a four-link neck that sways in an S and whips its head through a strike, a heavy jaw
	LeviathanEngine = {
		chains = {
			{
				name = "neck",
				links = { "Neck", "Neck2", "Neck3", "Neck4", "Head", "Jaw" },
				k = 48,
				damp = 0.48,
				max = 8,
				-- the clip's neck turn down the four links; the head and jaw keep their own keys
				spread = { 0.34, 0.26, 0.22, 0.18 },
				wave = { axis = 2, amp = 1.6, rate = 0.9, lag = 0.55 },
				fold = { v3(-6), v3(-8, 4), v3(-10, 6), v3(-10, 6), v3(-6), v3(20) },
				hang = 1.4,
			},
		},
		solo = { k = 220, damp = 0.6, max = 4 },
		breath = { amp = 0.8, rate = 0.22, lift = 0.5 },
		step = nil,
		windup = { crouch = 1.2, rise = 0.6, lean = 1.5 },
		recoil = { Neck = v3(-40), Neck3 = v3(-50), Head = v3(-60) },
		hit = { deg = 80, up = 0.5, down = 0.6 },
		foldGap = 0.16,
		still = { GearL = true, GearR = true, CogL = true, CogR = true, Turbine = true, Wheel = true },
	},
	-- the Storm Colossus: long arms that trail through each swing, a head that lags
	StormColossus = {
		chains = {
			{
				name = "armL",
				links = { "ArmL", "ForeL" },
				k = 55,
				damp = 0.5,
				max = 12,
				fold = { v3(-20, 0, -10), v3(30) },
				hang = 1.4,
			},
			{
				name = "armR",
				links = { "ArmR", "ForeR" },
				k = 55,
				damp = 0.5,
				max = 12,
				fold = { v3(-20, 0, 10), v3(30) },
				hang = 1.4,
			},
			{ name = "head", links = { "Head" }, k = 90, damp = 0.5, max = 8, fold = { v3(-22) }, hang = 1 },
		},
		solo = { k = 220, damp = 0.6, max = 5 },
		breath = { amp = 1, rate = 0.3, lift = 0.5 },
		step = nil,
		windup = { crouch = 1.2, rise = 0.8, lean = 2 },
		recoil = { Body = v3(-45), ArmL = v3(40), ArmR = v3(40) },
		hit = { deg = 90, up = 0.45, down = 0.6 },
		foldGap = 0.12,
		still = { Fan = true },
	},
	-- the Swarm Queen: shell wings that flutter after every move, a crown that bobs
	SwarmQueen = {
		chains = {
			{
				name = "shellL",
				links = { "ShellL" },
				k = 60,
				damp = 0.4,
				max = 12,
				wave = { axis = 3, amp = 3, rate = 3.2, lag = 0 },
				fold = { v3(0, 0, -30) },
				hang = 2,
			},
			{
				name = "shellR",
				links = { "ShellR" },
				k = 60,
				damp = 0.4,
				max = 12,
				wave = { axis = 3, amp = -3, rate = 3.2, lag = 0 },
				fold = { v3(0, 0, 30) },
				hang = -2,
			},
			{
				name = "crown",
				links = { "Crown" },
				k = 80,
				damp = 0.45,
				max = 9,
				fold = { v3(-24) },
				hang = 1.2,
			},
		},
		solo = { k = 200, damp = 0.55, max = 5 },
		breath = { amp = 1.2, rate = 0.35, lift = 0.6 },
		step = nil,
		windup = { crouch = 1.4, rise = 0.8, lean = 2 },
		recoil = { Body = v3(-40), Crown = v3(-60), ShellL = v3(0, 0, -60), ShellR = v3(0, 0, 60) },
		hit = { deg = 90, up = 0.4, down = 0.6 },
		foldGap = 0.14,
		still = { RingA = true, RingB = true },
	},
	-- Doctor Drizzle: pump arms that wobble on their mounts, the umbrella swaying on its pole
	DoctorDrizzle = {
		chains = {
			{
				name = "pumpL",
				links = { "PumpL" },
				k = 70,
				damp = 0.45,
				max = 9,
				fold = { v3(-20, 0, -10) },
				hang = 1.6,
			},
			{
				name = "pumpR",
				links = { "PumpR" },
				k = 70,
				damp = 0.45,
				max = 9,
				fold = { v3(-20, 0, 10) },
				hang = 1.6,
			},
			{
				name = "cockpit",
				links = { "Cockpit", "Brolly" },
				k = 60,
				damp = 0.4,
				max = 10,
				wave = { axis = 3, amp = 2.2, rate = 1.3, lag = 0.9 },
				fold = { v3(-10), v3(-30, 0, 12) },
				hang = 1.8,
			},
			{ name = "tank", links = { "Tank" }, k = 90, damp = 0.4, max = 6, fold = { v3(10) }, hang = 1.4 },
		},
		solo = { k = 200, damp = 0.55, max = 5 },
		breath = { amp = 0.9, rate = 0.3, lift = 0.5 },
		step = nil,
		windup = { crouch = 1, rise = 0.7, lean = 2 },
		recoil = { Body = v3(-40), Cockpit = v3(-50), Brolly = v3(-70) },
		hit = { deg = 90, up = 0.45, down = 0.6 },
		foldGap = 0.14,
		still = { PropL = true, PropR = true },
	},
} :: { [string]: Profile }

---------------------------------------------------------------------------
-- Building one boss's rig state
---------------------------------------------------------------------------

local function budgetOk(b: Budget?): Budget
	local x: Budget = b or { links = 8, springs = 40, step = 1 / 60, subs = 6 }
	return {
		links = math.max(1, math.floor(x.links)),
		springs = math.max(1, math.floor(x.springs)),
		step = math.clamp(x.step, 1 / 120, 1 / 15),
		-- at most this many spring sub-steps a pose (a slow frame or a far boss's 8 Hz pose never runs dozens)
		subs = math.max(1, math.floor(x.subs or 6)),
	}
end

-- Which springs run under a budget: each chain's first `links` links, then the solo segments, up to `springs`
local function assign(st: State)
	local left = st.budget.springs
	for _, sp in st.springs do
		sp.sim = false
	end
	for _, ch in st.profile.chains do
		for i, seg in ch.links do
			local sp = st.springs[seg]
			if sp and i <= st.budget.links and left > 0 then
				sp.sim = true
				left -= 1
			end
		end
	end
	-- the body takes hits first, then the rest in rig order
	local body = st.springs.Body
	if body and not body.sim and left > 0 then
		body.sim = true
		left -= 1
	end
	for _, seg in st.order do
		local sp = st.springs[seg]
		if sp and not sp.sim and not st.chainOf[seg] and left > 0 then
			sp.sim = true
			left -= 1
		end
	end
end

-- rig: Config.BossArt rig rows ({ name, parent, pivot }); centres: each segment's middle (studs from the feet; the
-- pivot when missing); budget: Config.Cinema.boss.rig's numbers for the preset
function BossRig.new(
	id: string,
	rig: { { name: string, parent: string, pivot: { number } } },
	centres: { [string]: V3 }?,
	budget: Budget?
): State?
	local profile = BossRig.PROFILES[id]
	if not profile then
		return nil
	end
	local st: State = {
		id = id,
		profile = profile,
		order = {},
		parent = {},
		pivot = {},
		centre = {},
		children = {},
		springs = {},
		chainOf = {},
		budget = budgetOk(budget),
		clock = 0,
		lastRoot = nil,
		struck = false,
	}
	for _, ch in profile.chains do
		for i, seg in ch.links do
			st.chainOf[seg] = { chain = ch, index = i }
		end
	end
	local still = profile.still or {}
	for _, r in rig do
		table.insert(st.order, r.name)
		st.parent[r.name] = r.parent
		st.pivot[r.name] = { r.pivot[1], r.pivot[2], r.pivot[3] }
		local c = centres and centres[r.name]
		st.centre[r.name] = if c then { c[1], c[2], c[3] } else { r.pivot[1], r.pivot[2], r.pivot[3] }
		st.children[r.parent] = st.children[r.parent] or {}
		table.insert(st.children[r.parent], r.name)
		if not still[r.name] then
			local co = st.chainOf[r.name]
			local k = if co then co.chain.k else profile.solo.k
			local damp = if co then co.chain.damp else profile.solo.damp
			st.springs[r.name] = {
				s = v3(),
				v = v3(),
				d = v3(),
				k = k,
				c = 2 * damp * math.sqrt(k),
				max = if co then co.chain.max else profile.solo.max,
				sim = false,
				hitAt = -math.huge,
				primed = false,
			}
		end
	end
	assign(st)
	return st
end

-- The device's preset changed: a new budget (links past it stop and rest)
function BossRig.setBudget(st: State, budget: Budget)
	st.budget = budgetOk(budget)
	assign(st)
	for _, sp in st.springs do
		if not sp.sim then
			sp.s = table.clone(sp.d)
			sp.v = v3()
		end
	end
end

-- How many springs run now (the frame cost)
function BossRig.springCount(st: State): number
	local n = 0
	for _, sp in st.springs do
		if sp.sim then
			n += 1
		end
	end
	return n
end

---------------------------------------------------------------------------
-- The layers (pure functions of time, tested on their own)
---------------------------------------------------------------------------

local function smooth(f: number): number
	f = math.clamp(f, 0, 1)
	return f * f * (3 - 2 * f)
end

-- The wind-up's Root height (studs) and chest lean (degrees, + leans back): it sinks into the anticipation peak, rises
-- into the strike, and the rise settles back over the recover
function BossRig.anticipation(p: Profile, windU: number?, peak: number?, recoverT: number?): (number, number)
	local w = p.windup
	if recoverT then
		local f = 1 - smooth(recoverT / 0.45)
		return w.rise * f, -w.lean * f
	end
	if not windU then
		return 0, 0
	end
	local pk = math.clamp(peak or 0.6, 0.05, 0.95)
	if windU <= pk then
		local f = smooth(windU / pk)
		return -w.crouch * f, w.lean * f
	end
	local f = smooth((windU - pk) / (1 - pk))
	return -w.crouch + (w.crouch + w.rise) * f, w.lean - 2 * w.lean * f
end

-- The walk's weight shift at u (0..1 of the cycle): the Root's roll (degrees), side shift and height (studs), and the
-- chest's counter-roll. The left foot plants on the first half (the hips over it), a dip at each footfall (0, 0.5).
function BossRig.weight(p: Profile, u: number, w: number): (number, number, number, number)
	local s = p.step
	if not s or w <= 0 then
		return 0, 0, 0, 0
	end
	local a = 2 * math.pi * u
	local roll = s.roll * math.sin(a) * w
	local shift = -s.shift * math.sin(a) * w
	local dip = -s.dip * (math.cos(2 * a) + 1) * 0.5 * w
	return roll, shift, dip, -roll * 0.6
end

-- The breath: the chest's swell (degrees) and the Root's lift (studs) at t, bigger each phase
function BossRig.breath(p: Profile, t: number, phase: number): (number, number)
	local b = p.breath
	local grow = 1 + 0.2 * (math.clamp(phase, 1, 3) - 1)
	local f = math.sin(2 * math.pi * b.rate * t)
	return b.amp * f * grow, b.lift * (f * 0.5 + 0.5) * grow
end

-- A chain link's idle wave at t (degrees on the wave's axis)
function BossRig.wave(ch: Chain, index: number, t: number, phase: number): number
	local w = ch.wave
	if not w then
		return 0
	end
	local grow = 1 + 0.25 * (math.clamp(phase, 1, 3) - 1)
	local along = index / math.max(#ch.links, 1) -- the tip swings widest
	return w.amp * grow * (0.4 + 0.6 * along) * math.sin(w.rate * t - (index - 1) * w.lag)
end

-- How far a defeat fold is (0..1, settling with a little bounce) for a link `index` along its chain
function BossRig.foldAt(p: Profile, index: number, deadT: number): number
	local tau = deadT - (index - 1) * p.foldGap
	if tau <= 0 then
		return 0
	end
	return 1 - math.exp(-4.5 * tau) * math.cos(6 * tau)
end

---------------------------------------------------------------------------
-- Impulses: hits and recoils
---------------------------------------------------------------------------

local function kickOne(st: State, seg: string, w: V3, scale: number)
	local sp = st.springs[seg]
	if not sp then
		return
	end
	sp.v[1] += w[1] * scale
	sp.v[2] += w[2] * scale
	sp.v[3] += w[3] * scale
end

-- Kick a segment's spring (deg/s)
function BossRig.kick(st: State, seg: string, w: V3, scale: number?)
	kickOne(st, seg, w, scale or 1)
end

-- The strike landed: the profile's recoil kicks (once per strike; BossRig.ready clears it for the next attack)
function BossRig.recoil(st: State, scale: number?)
	if st.struck then
		return
	end
	st.struck = true
	for seg, w in st.profile.recoil do
		kickOne(st, seg, w, scale or 1)
	end
end

function BossRig.ready(st: State)
	st.struck = false
end

local function cross(a: V3, b: V3): V3
	return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end

local function len(a: V3): number
	return math.sqrt(a[1] * a[1] + a[2] * a[2] + a[3] * a[3])
end

-- The segment nearest a point (studs from the feet, the boss's frame)
function BossRig.nearest(st: State, at: V3): string?
	local best, bestD = nil, math.huge
	for _, seg in st.order do
		if st.springs[seg] then
			local c = st.centre[seg]
			local d = (c[1] - at[1]) ^ 2 + (c[2] - at[2]) ^ 2 + (c[3] - at[3]) ^ 2
			if d < bestD then
				best, bestD = seg, d
			end
		end
	end
	return best
end

-- The turn (deg/s) a push `dir` at `at` gives a segment about its pivot: lever x push, at most `deg`
function BossRig.bendOf(st: State, seg: string, at: V3, dir: V3, strength: number): V3
	local p = st.pivot[seg]
	local lever = { at[1] - p[1], at[2] - p[2], at[3] - p[3] }
	local dl = len(dir)
	if dl < 1e-6 then
		return v3()
	end
	local d = { dir[1] / dl, dir[2] / dl, dir[3] / dl }
	local axis = cross(lever, d)
	local al = len(axis)
	if al < 1e-6 then
		-- straight down the lever: bend it about the horizontal across the push
		axis = cross({ 0, 1, 0 }, d)
		al = len(axis)
		if al < 1e-6 then
			axis, al = { 1, 0, 0 }, 1
		end
	end
	local m = st.profile.hit.deg * math.clamp(strength, 0, 1)
	return { axis[1] / al * m, axis[2] / al * m, axis[3] / al * m }
end

-- A hit at `at` pushing along `dir` (the boss's frame, studs from its feet): the nearest segment bends away from the
-- blow, its parents and children a share each step away. strength 0..1 (Config.Cinema.boss.rig.hit for a light hit,
-- 1 for a heavy one); at most one every `gap` s a segment. Returns the bent segment (nil when it was too soon).
function BossRig.hit(st: State, at: V3, dir: V3, strength: number, gap: number?): string?
	local seg = BossRig.nearest(st, at)
	if not seg then
		return nil
	end
	local sp = st.springs[seg]
	if not sp or st.clock - sp.hitAt < (gap or 0) then
		return nil
	end
	sp.hitAt = st.clock
	local w = BossRig.bendOf(st, seg, at, dir, strength)
	kickOne(st, seg, w, 1)
	local h = st.profile.hit
	-- up the parents (the body takes the shock), then down the children (the limb whips)
	local share, up = h.up, st.parent[seg]
	while up and up ~= "Root" and share > 0.05 do
		kickOne(st, up, w, share)
		share *= h.up
		up = st.parent[up]
	end
	local function down(s: string, f: number)
		if f <= 0.05 then
			return
		end
		for _, c in st.children[s] or {} do
			kickOne(st, c, w, f)
			down(c, f * h.down)
		end
	end
	down(seg, h.down)
	return seg
end

---------------------------------------------------------------------------
-- One frame
---------------------------------------------------------------------------

local function vecOf(pose: Pose, seg: string): Vec
	local v = pose[seg]
	if not v then
		v = { 0, 0, 0, 0, 0, 0 }
		pose[seg] = v
	end
	return v
end

-- Layer the joints over a sampled BossPose pose (changed in place) for dt seconds. Returns the springs it ran.
function BossRig.apply(st: State, pose: Pose, dt: number, ctx: Ctx): number
	local p = st.profile
	st.clock += dt
	local still = p.still or {}
	local calm = if ctx.busy then 0.45 else 1
	local dead = ctx.deadT ~= nil
	-- 1. curves: a clip's turn of a chain's first link shared down its links
	for _, ch in p.chains do
		local sp = ch.spread
		if sp then
			local first = pose[ch.links[1]]
			if first then
				local r1, r2, r3 = first[1], first[2], first[3]
				for i = 1, math.min(#sp, #ch.links) do
					local v = vecOf(pose, ch.links[i])
					if i == 1 then
						v[1], v[2], v[3] = r1 * sp[1], r2 * sp[1], r3 * sp[1]
					else
						v[1] += r1 * sp[i]
						v[2] += r2 * sp[i]
						v[3] += r3 * sp[i]
					end
				end
			end
		end
		-- 2. the idle wave (a tail's swish, a neck's sway), easing off in a move, gone once it is down
		if ch.wave and not dead then
			for i, seg in ch.links do
				local v = vecOf(pose, seg)
				v[ch.wave.axis] += BossRig.wave(ch, i, ctx.t, ctx.phase) * calm
			end
		end
		-- 3. the defeat folds the chain link by link
		if dead and ch.fold then
			for i, seg in ch.links do
				local f = ch.fold[i]
				if f then
					local a = BossRig.foldAt(p, i, ctx.deadT :: number)
					local v = vecOf(pose, seg)
					v[1] += f[1] * a
					v[2] += f[2] * a
					v[3] += f[3] * a
				end
			end
		end
	end
	-- 4. the body: breath, the walk's weight shift, the wind-up's sink and rise
	local root = vecOf(pose, "Root")
	local body = if st.pivot.Body then vecOf(pose, "Body") else nil
	if not dead then
		local swell, lift = BossRig.breath(p, ctx.t, ctx.phase)
		root[5] += lift * calm
		if body then
			body[1] += swell * calm
		end
		local roll, shift, dip, counter = BossRig.weight(p, ctx.walkU, ctx.walkW)
		root[3] += roll
		root[4] += shift
		root[5] += dip
		if body then
			body[3] += counter
		end
		local sink, lean = BossRig.anticipation(p, ctx.windU, ctx.peak, ctx.recoverT)
		root[5] += sink
		if body then
			body[1] += lean
		end
	end
	-- 5. the springs, parents first: each chases its parents' turn; its lag (and any hit) is its offset
	local acc: { [string]: V3 } = { Root = { root[1], root[2], root[3] } }
	local rootY = root[5]
	-- the Root's vertical speed (studs a second, capped): hanging links swing against it
	local drop = if st.lastRoot and dt > 0 then math.clamp((rootY - st.lastRoot) / dt, -30, 30) else 0
	st.lastRoot = rootY
	local h = st.budget.step
	-- capped (the missions lane's phone pass, 2026-11-23): past `subs` steps the springs run only that much time, so a
	-- hitch costs no more than a normal frame and the springs never take one long, unstable step
	local n = math.clamp(math.ceil(dt / h - 1e-6), 1, st.budget.subs or 6)
	local sub = math.min(dt, n * h) / n
	local slack = if dead then 0.45 else 1
	local ran = 0
	for _, seg in st.order do
		local par = st.parent[seg]
		local base = acc[par] or acc.Root
		local v = pose[seg]
		local sp = st.springs[seg]
		local off1, off2, off3 = 0, 0, 0
		if sp and sp.sim and not still[seg] then
			ran += 1
			local co = st.chainOf[seg]
			local hang = if co and co.chain.hang then co.chain.hang else 0
			-- the target: its parents' turn (and a hanging link's swing as the boss drops)
			if not sp.primed then
				-- its first step starts it at rest on its parents' turn (no lag out of nowhere)
				sp.primed = true
				sp.s[1], sp.s[2], sp.s[3] = base[1], base[2], base[3]
				sp.d[1], sp.d[2], sp.d[3] = base[1], base[2], base[3]
			end
			local d0 = sp.d
			local t1, t2, t3 = base[1] - drop * hang * 0.25, base[2], base[3]
			local k, c = sp.k * slack, sp.c * math.sqrt(slack)
			for i = 1, n do
				local f = i / n
				local g1 = d0[1] + (t1 - d0[1]) * f
				local g2 = d0[2] + (t2 - d0[2]) * f
				local g3 = d0[3] + (t3 - d0[3]) * f
				local s, vv = sp.s, sp.v
				vv[1] += (k * (g1 - s[1]) - c * vv[1]) * sub
				vv[2] += (k * (g2 - s[2]) - c * vv[2]) * sub
				vv[3] += (k * (g3 - s[3]) - c * vv[3]) * sub
				s[1] += vv[1] * sub
				s[2] += vv[2] * sub
				s[3] += vv[3] * sub
			end
			d0[1], d0[2], d0[3] = base[1], base[2], base[3]
			-- keep the spring near its target (a long hitch never winds it up past its limit)
			local m = sp.max
			for i = 1, 3 do
				local o = sp.s[i] - d0[i]
				if o > m * 1.5 then
					sp.s[i] = d0[i] + m * 1.5
					sp.v[i] = 0
				elseif o < -m * 1.5 then
					sp.s[i] = d0[i] - m * 1.5
					sp.v[i] = 0
				end
			end
			off1 = math.clamp(sp.s[1] - d0[1], -m, m)
			off2 = math.clamp(sp.s[2] - d0[2], -m, m)
			off3 = math.clamp(sp.s[3] - d0[3], -m, m)
			if off1 ~= 0 or off2 ~= 0 or off3 ~= 0 then
				v = vecOf(pose, seg)
				v[1] += off1
				v[2] += off2
				v[3] += off3
			end
		elseif sp then
			sp.d[1], sp.d[2], sp.d[3] = base[1], base[2], base[3]
			sp.s[1], sp.s[2], sp.s[3] = base[1], base[2], base[3]
		end
		local own = pose[seg]
		if own then
			acc[seg] = { base[1] + own[1], base[2] + own[2], base[3] + own[3] }
		else
			acc[seg] = base
		end
	end
	return ran
end

-- The biggest turn this layer can add to a segment (degrees: its spring's limit plus its curve, wave and fold), for
-- the tests' few-studs check
function BossRig.reach(st: State, seg: string): number
	local p = st.profile
	local sp = st.springs[seg]
	local m = if sp then sp.max else 0
	local co = st.chainOf[seg]
	if co then
		local ch = co.chain
		if ch.wave then
			m += math.abs(ch.wave.amp) * 1.5
		end
		local f = ch.fold and ch.fold[co.index]
		if f then
			m += (math.abs(f[1]) + math.abs(f[2]) + math.abs(f[3])) * 1.2
		end
	end
	if seg == "Body" then
		m += p.breath.amp * 1.4 + p.windup.lean + (if p.step then p.step.roll * 0.6 else 0)
	end
	return m
end

return BossRig
