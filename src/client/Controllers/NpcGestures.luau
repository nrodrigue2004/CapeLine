--!strict
-- NpcGestures: idle variety for the quest givers and the named helpers (pt-anims, nate's playtest 2026-11-19:
-- "for animations don't forget about ... npcs"). The server tags their rigs "NpcGesture" (attribute Gesture:
-- "giver" or "helper"); on this device the nearest few (Config.Presets gestureNear / gestureMax) play
-- Shared.NpcAnim's people clips on their upper body: a wave when a hero first comes near, the talk while one
-- stands close, a beckon or a point when one is in sight, otherwise arms crossed, a look round, a check of the
-- time or a shrug every few seconds. Written to Motor6D.Transform in PreSimulation (local to this device, like
-- every other pose), under FrameProf. Looks only.
-- * gaps128 (nate: "npcs in capeline kinda just floating ... at least give them believable idle poses"): under every
--   gesture runs Shared.NpcAnim.stand, the living stand (a stance per person: weight on a leg, clasped hands or
--   arms easy; breathing, a slow sway, the head looking about, a weight shift now and then), and the head turns
--   to a hero who comes over. Past the animated few they hold their stance still (not the bind pose).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NpcAnim = require(Shared:WaitForChild("NpcAnim"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local RigJoints = require(Shared:WaitForChild("RigJoints"))
local QualityController = require(script.Parent.QualityController)
local PhaseClient = require(script.Parent.PhaseClient) -- "Hide you fully" (nate, 2026-11-20)

local NpcGestures = {}

type Person = {
	model: Model,
	root: BasePart?,
	motors: { [string]: Motor6D },
	kind: string,
	clip: string?,
	at: number,
	held: boolean,
	nextAt: number,
	greeted: boolean,
	seed: number,
	touched: { [Motor6D]: boolean },
	stand: number, -- the stance seed (fixed per person; seed moves on with every pick)
	clock: number, -- their own time offset, so two givers never breathe in step
	look: number, -- the head's turn toward a hero (degrees, eased)
	still: boolean, -- holding their stance still (out of range)
}

local TAG = "NpcGesture"
local G = NpcAnim.people
local people: { [Model]: Person } = {}
local scratch: { [string]: { number } } = {}
local RAD = math.rad

-- Motor6Ds or AnimationConstraints (Shared.RigJoints; fix-anims 2026-11-19), both posed on Transform
local function motorsOf(m: Model): { [string]: Motor6D }
	return RigJoints.of(m) :: any
end

-- a person's stance from their name (the same giver stands the same way on every device and every visit)
local function standSeed(m: Instance): number
	local h = 7
	for i = 1, #m.Name do
		h = (h * 131 + string.byte(m.Name, i)) % 100003
	end
	return (h % 1000) / 1000
end

local function add(m: Instance)
	if not m:IsA("Model") or people[m] then
		return
	end
	local motors = motorsOf(m)
	local root = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
	local kind = m:GetAttribute("Gesture")
	people[m] = {
		model = m,
		root = if root and root:IsA("BasePart") then root else nil,
		motors = motors,
		kind = if type(kind) == "string" then kind else "giver",
		clip = nil,
		at = 0,
		held = false,
		nextAt = os.clock() + math.random() * 3,
		greeted = false,
		seed = math.random(),
		touched = {},
		stand = standSeed(m),
		clock = math.random() * 60,
		look = 0,
		still = false,
	}
end

local function rest(p: Person)
	for m in p.touched do
		m.Transform = CFrame.identity
	end
	table.clear(p.touched)
end

local standScratch: { [string]: { number } } = {}

local function cf(a: { number }): CFrame
	local c = CFrame.Angles(RAD(a[1] or 0), RAD(a[2] or 0), RAD(a[3] or 0))
	return if a[4] then CFrame.new(0, a[4], 0) * c else c
end

-- out of range: their stance held still, written once (cheap), never the bind pose
local function hold(p: Person)
	if p.still then
		return
	end
	if not next(p.motors) then
		p.motors = motorsOf(p.model)
	end
	rest(p)
	local pose = NpcAnim.stand(p.stand, p.clock, standScratch)
	for joint, a in pose do
		local m = p.motors[joint]
		if m then
			m.Transform = cf(a)
			p.touched[m] = true
		end
	end
	p.still = true
end

-- the nearest hero's position to a person, or nil (for the head's turn)
local function heroNear(pos: Vector3, range: number): Vector3?
	local best, at = range, nil
	for _, pl in Players:GetPlayers() do
		local ch = pl.Character
		local r = ch and ch.PrimaryPart
		if r and PhaseClient.seesPlayer(pl) then
			local d = (r.Position - pos).Magnitude
			if d < best then
				best, at = d, r.Position
			end
		end
	end
	return at
end

-- the nearest hero's distance from a person (studs)
local function heroDistance(pos: Vector3): number
	local best = math.huge
	for _, pl in Players:GetPlayers() do
		local ch = pl.Character
		local r = ch and ch.PrimaryPart
		if r and PhaseClient.seesPlayer(pl) then
			best = math.min(best, (r.Position - pos).Magnitude)
		end
	end
	return best
end

local order: { Person } = {}
local dist: { [Person]: number } = {}
local function nearer(a: Person, b: Person): boolean
	return dist[a] < dist[b]
end

local function update(dt: number?)
	local now = os.clock()
	local Q = QualityController.preset
	local near, most = Q.gestureNear or 70, Q.gestureMax or 8
	local cam = Workspace.CurrentCamera
	local eye = cam and cam.CFrame.Position or Vector3.zero
	table.clear(order)
	table.clear(dist)
	for m, p in people do
		if not m.Parent then
			people[m] = nil
		elseif p.root then
			local d = (p.root.Position - eye).Magnitude
			if d <= near then
				dist[p] = d
				table.insert(order, p)
			else
				hold(p)
			end
		end
	end
	table.sort(order, nearer)
	for i, p in order do
		if i > most then
			hold(p)
			continue
		end
		p.still = false
		if not next(p.motors) then
			p.motors = motorsOf(p.model) -- streamed in after the tag
		end
		local root = p.root :: BasePart
		local hero = heroDistance(root.Position)
		if hero > G.farRange then
			p.greeted = false -- they wave again the next time someone comes over
		end
		local clip = p.clip
		local c = clip and NpcAnim.CLIPS[clip]
		local t = now - p.at
		local done = c == nil or (not p.held and t >= c.dur)
		if p.held and clip then
			-- the talk lasts while a hero stands close
			local want = NpcAnim.gesture(p.kind, hero, p.greeted, 0)
			if want ~= clip then
				done = true
			end
		end
		local arrived = hero <= G.nearRange and not p.greeted -- a hero walked up: greet them now
		if done and (now >= p.nextAt or arrived) then
			p.seed = (p.seed * 9301 + 0.49297) % 1
			local pick, held = NpcAnim.gesture(p.kind, hero, p.greeted, p.seed)
			if pick == (NpcAnim.PEOPLE[p.kind] or {}).near then
				p.greeted = true
			end
			p.clip, p.at, p.held = pick, now, held
			p.nextAt = now + G.every[1] + p.seed * (G.every[2] - G.every[1])
			clip, c, t = pick, NpcAnim.CLIPS[pick], 0
		elseif done then
			p.clip = nil
			clip, c = nil, nil
		end
		-- the living stand under everything, then the gesture over it (faded in and out)
		local base = NpcAnim.stand(p.stand, now + p.clock, standScratch)
		local w = 0
		local pose: { [string]: { number } }? = nil
		if c and clip then
			w = NpcAnim.weight(t, c.dur, G.fade, p.held or c.loop)
			pose = NpcAnim.sample(clip, t, scratch)
		end
		-- the head (and a little of the chest) turns to a hero who comes over, eased, at most 50 degrees
		local want = 0
		local other = heroNear(root.Position, G.farRange)
		if other then
			local d = root.CFrame:PointToObjectSpace(other)
			want = math.clamp(math.deg(math.atan2(-d.X, -d.Z)), -50, 50)
		end
		p.look += (want - p.look) * (1 - math.exp(-3 * (dt or 1 / 60)))
		for joint, m in p.motors do
			local b = base[joint]
			local g = pose and pose[joint]
			local out: CFrame? = nil
			if b and g then
				out = cf(b):Lerp(cf(g), w)
			elseif g then
				out = CFrame.identity:Lerp(cf(g), w)
			elseif b then
				out = cf(b)
			end
			if joint == "Neck" then
				out = (out or CFrame.identity) * CFrame.Angles(0, RAD(p.look * 0.7), 0)
			elseif joint == "Waist" then
				out = (out or CFrame.identity) * CFrame.Angles(0, RAD(p.look * 0.25), 0)
			end
			if out then
				m.Transform = out
				p.touched[m] = true
			elseif p.touched[m] then
				m.Transform = CFrame.identity
				p.touched[m] = nil
			end
		end
	end
end

function NpcGestures.init()
	for _, m in CollectionService:GetTagged(TAG) do
		add(m)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(m)
		people[m :: Model] = nil
	end)
	RunService.PreSimulation:Connect(FrameProf.wrap("NpcGestures", update))
end

return NpcGestures
