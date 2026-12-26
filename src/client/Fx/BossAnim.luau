--!strict
-- BossAnim: the world bosses and the War-Frame in motion (the boss pass, 2026-11-19). WorldFx builds a boss from its
-- meshes (or the part-built look) with each piece tagged by its rig segment (Config.BossArt seg and rig); this poses
-- the segments from Shared.BossPose every frame: the idle breathing (bigger and faster each phase), Rustjaw's walk,
-- each attack's wind-up timed to its warning so the strike lands on the hit, the recover, a flinch on a big hit,
-- the weak points exposed after a hazard or a broken shield, the plate break stagger and the enrage roar at 66% and
-- 33%, the defeat collapse and the entrance. The Leviathan's gears, turbine and tide wheel turn all the time.
-- Draw only: BossSim's hit boxes, shapes and times never change (the model's visual moves a few studs at most).
-- Cheap: one BulkMoveTo for every piece; 60 Hz near on high, 30 Hz on low, less far away (QualityController).
-- The joints pass (2026-11-23, EL 210): Shared.BossRig layers living joints over the clips: chains that curve and lag
-- with follow-through (the Leviathan's four-link neck, the Maw's five-link tail, jaws, arms, wings, the umbrella),
-- weight shifts on Rustjaw's steps, a sink into every wind-up and a recoil kick at the strike, hits that bend the
-- segment they land on (BossAnim.hit), the defeat folding link by link, and breathing the chains follow. Its springs
-- are budgeted by preset (Config.Cinema.boss.rig: fewer chain links on low).
-- The giants (2026-12-25): a boss drawn `grow` times its look's size (pivots and moves with it); one with a `hunch` clip
-- always stands in it; BossAnim.crawl puts it down on one arm (its `crawl` pose and `crawlWalk`); BossAnim.point gives
-- a spot of its posed body in the world (what a climber holds on to).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local BossPose = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BossPose"))
local BossRig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BossRig"))
local QualityController = require(script.Parent.Parent.Controllers.QualityController)

local BossAnim = {}

local RIG = Config.Cinema.boss.rig

type Piece = { part: BasePart, seg: string, rest: CFrame }
type Action = { clip: BossPose.Clip, start: number, w: number }
export type Anim = {
	id: string,
	set: BossPose.Set,
	root: BasePart,
	rig: { { name: string, parent: string, pivot: Vector3 } },
	pieces: { Piece },
	byPart: { [BasePart]: Piece },
	actions: { Action },
	attack: { id: string, start: number, warn: number, hazard: boolean, weak: boolean?, peak: number }?,
	clock: number,
	idleT: number,
	walkW: number,
	phase: number,
	acc: number,
	lastHp: number?,
	lastFlinch: number,
	spinT: number,
	pose: BossPose.Pose,
	parts: { BasePart },
	cfs: { CFrame },
	conns: { RBXScriptConnection },
	dead: boolean,
	holds: { [string]: { want: number, w: number } }, -- held poses (Doctor Drizzle's folded umbrella), eased in and out
	joints: BossRig.State?, -- the living joints over the clips (Shared.BossRig)
	preset: string, -- the preset its joint budget is for
	deadAt: number?, -- when the defeat began (the chains fold from here)
	lastRoot: CFrame, -- where its feet were drawn last (hits come in world space)
	grow: number, -- how much bigger than its look's own size it is drawn
	crawling: boolean, -- down on one arm
	xf: { [string]: CFrame }, -- each segment's pose now, from its feet
}

local function v3(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

-- Start animating a built boss model (its Root part is the feet's frame, every other BasePart a piece). Parts with
-- no Seg attribute ride on the Body (objectives on the body, the War-Frame's shield bubble).
function BossAnim.attach(id: string, model: Model, grow: number?): Anim?
	local set = BossPose.SETS[id]
	local fit = Config.BossArt[id]
	local root = model:FindFirstChild("Root") :: BasePart?
	if not (set and fit and fit.rig and root) then
		return nil
	end
	local g = grow or 1
	local rig = {}
	for _, r in fit.rig do
		table.insert(rig, { name = r.name, parent = r.parent, pivot = v3(r.pivot) * g })
	end
	local a: Anim = {
		id = id,
		set = set,
		root = root,
		rig = rig,
		pieces = {},
		byPart = {},
		actions = {},
		attack = nil,
		clock = 0,
		idleT = 0,
		walkW = 0,
		phase = 1,
		acc = 0,
		lastHp = nil,
		lastFlinch = 0,
		spinT = 0,
		pose = {},
		parts = {},
		cfs = {},
		conns = {},
		dead = false,
		holds = {},
		joints = nil,
		preset = QualityController.name,
		deadAt = nil,
		lastRoot = root.CFrame,
		grow = g,
		crawling = false,
		xf = {},
	}
	if set.clips.hunch then
		a.holds.hunch = { want = 1, w = 1 }
	end
	local function add(p: Instance)
		if not p:IsA("BasePart") or p == root or a.byPart[p] then
			return
		end
		local seg = p:GetAttribute("Seg")
		local piece: Piece = {
			part = p,
			seg = if type(seg) == "string" then seg else "Body",
			rest = root.CFrame:ToObjectSpace(p.CFrame),
		}
		a.byPart[p] = piece
		table.insert(a.pieces, piece)
	end
	for _, p in model:GetChildren() do
		add(p)
	end
	-- each segment's middle (its pieces' rest centres, studs from the feet): where a hit picks the segment it bends
	local sums: { [string]: { number } } = {}
	for _, piece in a.pieces do
		local c = piece.rest.Position
		local t = sums[piece.seg] or { 0, 0, 0, 0 }
		t[1] += c.X
		t[2] += c.Y
		t[3] += c.Z
		t[4] += 1
		sums[piece.seg] = t
	end
	local centres: { [string]: { number } } = {}
	for seg, t in sums do
		centres[seg] = { t[1] / t[4] / g, t[2] / t[4] / g, t[3] / t[4] / g }
	end
	a.joints = BossRig.new(id, fit.rig, centres, RIG[a.preset] or RIG.medium)
	-- a plate that breaks off (WorldFx moves it out of the model) stops following; a late part (the shield) joins
	table.insert(a.conns, model.ChildAdded:Connect(add))
	table.insert(
		a.conns,
		model.ChildRemoved:Connect(function(p)
			local piece = p:IsA("BasePart") and a.byPart[p :: BasePart]
			if piece then
				a.byPart[p :: BasePart] = nil
				local i = table.find(a.pieces, piece)
				if i then
					table.remove(a.pieces, i)
				end
			end
		end)
	)
	return a
end

function BossAnim.detach(a: Anim)
	for _, c in a.conns do
		c:Disconnect()
	end
	table.clear(a.conns)
end

-- A one-shot clip (flinch, weak, stagger, enrage, defeat, land, shot), optionally after a delay
function BossAnim.play(a: Anim, name: string, delay: number?, weight: number?)
	local c = a.set.clips[name]
	if not c or a.dead then
		return
	end
	if name == "defeat" then
		a.deadAt = a.clock + (delay or 0)
		a.dead = true
		a.attack = nil
		table.clear(a.actions)
	end
	table.insert(a.actions, { clip = c, start = a.clock + (delay or 0), w = weight or 1 })
end

-- A held pose (a clip's last key) eased toward weight `want` (0 lets it go): Doctor Drizzle's umbrella tipping back
-- when it folds ("shut") and swinging over the cockpit again when it opens
function BossAnim.hold(a: Anim, name: string, want: number)
	if not a.set.clips[name] then
		return
	end
	local h = a.holds[name]
	if not h then
		h = { want = want, w = want }
		a.holds[name] = h
	end
	h.want = math.clamp(want, 0, 1)
end

-- Down on one arm for good (or drawn there from the start: `now`, a hero who came late)
function BossAnim.crawl(a: Anim, now: boolean?)
	if a.crawling or not a.set.clips.crawl then
		return
	end
	a.crawling = true
	BossAnim.hold(a, "crawl", if now then 1 else 0)
	BossAnim.hold(a, "crawl", 1)
	BossAnim.hold(a, "hunch", 0)
end

-- A spot of its look (studs from its feet at its own size) riding on segment `seg`, in the world as it is posed now
function BossAnim.point(a: Anim, seg: string, at: Vector3): Vector3
	return a.lastRoot * ((a.xf[seg] or a.xf.Root or CFrame.identity) * (at * a.grow))
end

-- An attack's warning began (Boss.Attack warn from the boss itself): the wind-up runs over the warning
function BossAnim.attack(a: Anim, attackId: string, warn: number)
	if a.dead or not a.set.attacks[attackId] then
		return
	end
	local hazard = false
	for _, atk in Config.Boss.bosses[a.id].attacks do
		if atk.id == attackId then
			hazard = atk.hazard == true
		end
	end
	local timing = BossPose.timing(a.id, attackId, warn)
	local peak = if timing and warn > 0 then timing.peak / warn else 0.6
	a.attack = { id = attackId, start = a.clock, warn = warn, hazard = hazard, weak = false, peak = peak }
	if a.joints then
		BossRig.ready(a.joints)
	end
end

-- A hit landed on the boss at `at` (world) pushed along `dir`: the segment it lands on bends away and springs back
-- (a heavy hit or a crit bends it fully). Draw only.
function BossAnim.hit(a: Anim, at: Vector3, dir: Vector3, heavy: boolean)
	local j = a.joints
	if not j or a.dead then
		return
	end
	local p = a.lastRoot:PointToObjectSpace(at) / a.grow
	local d = a.lastRoot:VectorToObjectSpace(dir)
	BossRig.hit(j, { p.X, p.Y, p.Z }, { d.X, d.Y, d.Z }, if heavy then RIG.heavy else RIG.hit, RIG.hitGap)
end

-- The strike arrived from the server: snap the clip to its hit if the client ran early or late
function BossAnim.strike(a: Anim, attackId: string)
	local atk = a.attack
	if atk and atk.id == attackId then
		atk.start = a.clock - atk.warn
	end
end

-- (polish pass 20) its max health changed by `k` at the same share (the crowd it follows): the hp it remembers moves
-- with it, so the change never reads as a big hit
function BossAnim.rebase(a: Anim, k: number)
	if a.lastHp then
		a.lastHp *= k
	end
end

-- A Boss.State: a big hp drop flinches it; the phase grows the idle
function BossAnim.state(a: Anim, hp: number?, max: number?, phase: number?)
	a.phase = math.clamp(phase or a.phase, 1, 3)
	if hp and max and a.lastHp then
		if BossPose.bigHit(a.lastHp - hp, max) and a.clock - a.lastFlinch >= BossPose.flinchGap then
			a.lastFlinch = a.clock
			BossAnim.play(a, "flinch", 0, if a.attack then 0.5 else 1)
		end
	end
	a.lastHp = hp
end

-- The phase changed: plates break (stagger), then the enrage roar
function BossAnim.phase(a: Anim, phase: number)
	a.phase = math.clamp(phase, 1, 3)
	BossAnim.play(a, "stagger")
	local st = a.set.clips.stagger
	BossAnim.play(a, "enrage", if st then st.dur * 0.75 else 1)
end

local function rateNow(a: Anim): number
	local q = QualityController.name
	local cam = Workspace.CurrentCamera
	local d = if cam then (cam.CFrame.Position - a.root.Position).Magnitude else 0
	local hz = if q == "low" then 30 elseif q == "medium" then 45 else 60
	if d > 900 then
		hz = math.min(hz, 8)
	elseif d > 500 then
		hz = math.min(hz, 20)
	end
	return 1 / hz
end

local function angles(v: { number }, extra: CFrame?): CFrame
	local r = CFrame.Angles(math.rad(v[1]), math.rad(v[2]), math.rad(v[3]))
	return if extra then r * extra else r
end

local AXIS = { x = Vector3.xAxis, y = Vector3.yAxis, z = Vector3.zAxis }

-- One frame: rootCF is where the boss's feet are now (WorldFx's eased position and yaw, plus its lift); moving says
-- it walks this frame. Writes every piece's CFrame (and the Root part's).
function BossAnim.step(a: Anim, rootCF: CFrame, dt: number, moving: boolean?)
	a.clock += dt
	a.spinT += dt * BossPose.spinScale(a.phase, a.attack ~= nil)
	a.walkW = math.clamp(a.walkW + (if moving and not a.dead then dt else -dt) * 2.5, 0, 1)
	a.idleT += dt * BossPose.idleRate[a.phase]
	a.acc += dt
	if a.acc < rateNow(a) then
		return
	end
	local held = a.acc -- the time since the last pose (the held poses ease over it)
	a.acc = 0
	-- the layers: idle (and the walk), then the attack and the one-shots on top
	local pose = a.pose
	for _, v in pose do
		table.clear(v)
	end
	table.clear(pose)
	local busy = a.attack ~= nil or a.dead
	local idleW = (if busy then 0.5 else 1) * (1 - a.walkW * 0.5) * (if a.dead then 0 else 1)
	BossPose.add(pose, BossPose.sample(a.set.clips.idle, a.idleT), idleW * BossPose.idleScale[a.phase])
	local walk = if a.crawling then a.set.clips.crawlWalk or a.set.clips.walk else a.set.clips.walk
	if walk and a.walkW > 0 then
		BossPose.add(pose, BossPose.sample(walk, a.clock), a.walkW)
	end
	local atk = a.attack
	if atk then
		local p, stage = BossPose.attack(a.id, atk.id, a.clock - atk.start, atk.warn)
		if p then
			BossPose.add(pose, p, 1)
		else
			a.attack = nil
		end
		if
			stage == "recover"
			and atk.hazard
			and not atk.weak
			and a.clock - atk.start - atk.warn >= BossPose.weakAfter
		then
			-- after a hazard it is spent for a moment: the weak points show (blending in as the recover fades out)
			atk.weak = true
			BossAnim.play(a, "weak")
		end
	end
	for name, h in a.holds do
		h.w += math.clamp(h.want - h.w, -held * 2, held * 2)
		local c = a.set.clips[name]
		if c and h.w > 0.001 then
			BossPose.add(pose, BossPose.sample(c, c.dur), h.w)
		end
	end
	for i = #a.actions, 1, -1 do
		local act = a.actions[i]
		local t = a.clock - act.start
		if t >= 0 then
			if t > act.clip.dur and act.clip ~= a.set.clips.defeat then
				table.remove(a.actions, i)
			else
				BossPose.add(pose, BossPose.sample(act.clip, t), act.w)
			end
		end
	end
	-- the living joints on top (Shared.BossRig): curves, lag, weight, anticipation, recoil, hits, the fold, breath
	local j = a.joints
	if j then
		if a.preset ~= QualityController.name then
			a.preset = QualityController.name
			BossRig.setBudget(j, RIG[a.preset] or RIG.medium)
		end
		local windU, recoverT, peak = nil, nil, nil
		local at = a.attack
		if at then
			local e = a.clock - at.start
			if e < at.warn then
				windU = math.clamp(e / math.max(at.warn, 1e-3), 0, 1)
				peak = at.peak
			else
				recoverT = e - at.warn
				BossRig.recoil(j, 1)
			end
		end
		local walkU = if walk and walk.dur > 0 then (a.clock % walk.dur) / walk.dur else 0
		BossRig.apply(j, pose, held, {
			t = a.clock,
			phase = a.phase,
			busy = busy or #a.actions > 0,
			walkW = a.walkW,
			walkU = walkU,
			windU = windU,
			peak = peak,
			recoverT = recoverT,
			deadT = if a.deadAt and a.clock >= a.deadAt then a.clock - a.deadAt else nil,
		})
	end
	-- the segments, parents first: each turns about its pivot in its parent's frame
	local xf: { [string]: CFrame } = {}
	local r = pose.Root
	local g = a.grow
	xf.Root = if r then CFrame.new(r[4] * g, r[5] * g, r[6] * g) * angles(r) else CFrame.identity
	local spin = a.set.spin
	for _, seg in a.rig do
		local v = pose[seg.name]
		local s = spin and spin[seg.name]
		local local_ = CFrame.identity
		if v or s then
			local extra = if s
				then CFrame.fromAxisAngle(AXIS[s.axis], math.rad(BossPose.spinAngle(s.rate, a.spinT, 1)))
				else nil
			local vv = v or { 0, 0, 0, 0, 0, 0 }
			local p = seg.pivot
			local_ = CFrame.new(p.X + vv[4] * g, p.Y + vv[5] * g, p.Z + vv[6] * g)
				* angles(vv, extra)
				* CFrame.new(-p)
		end
		xf[seg.name] = (xf[seg.parent] or xf.Root) * local_
	end
	a.xf = xf
	local parts, cfs = a.parts, a.cfs
	table.clear(parts)
	table.clear(cfs)
	a.lastRoot = rootCF
	table.insert(parts, a.root)
	table.insert(cfs, rootCF)
	for _, piece in a.pieces do
		table.insert(parts, piece.part)
		table.insert(cfs, rootCF * (xf[piece.seg] or xf.Root) * piece.rest)
	end
	Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

return BossAnim
