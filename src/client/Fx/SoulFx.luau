-- SoulFx: the Soul path's moments that are more than one cast's look (id Spirit, shown as Soul since the rework,
-- 2026-11-21). CombatClient hands it every Soul result:
-- * Out of Body: the body left behind is a grey slumped husk where the hero stood, a glowing soul thread (one Beam,
--   no per-frame code) running from its chest to the flying soul for the walk
-- * Spectral Double: a see-through double stands at the hero's shoulder for the buff (it follows the hero); every
--   copy it lands (an ECHO record) is a ghost palm streaking from it to each robot hit
-- * Core Rip: the robot's spark core tears out of its chest plate and flies to the hero's hand before the hurl
-- * Soul Harvest: a fallen robot's core flies to the reaper (an END record with r.x = -3)
-- Everything comes out of FxLib's budgets per preset and is part-built (PLACEHOLDER ART until the VFX pass).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local FrameProf = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FrameProf"))

local AbilityFx = require(script.Parent.AbilityFx)
local FxLib = require(script.Parent.FxLib)

local SoulFx = {}

local A = Config.Abilities
local UP = Vector3.new(0, 1, 0)
local WHITE = Color3.new(1, 1, 1)
local HUSK = Color3.fromRGB(120, 125, 135)
local HARVEST_MARK = -3 -- CombatService: an END record of a fallen robot's core flying to its reaper

local function rootOf(userId: number?): BasePart?
	local p = userId and Players:GetPlayerByUserId(userId)
	local char = p and p.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function colors(): (Color3, Color3)
	local c = A.setColor.Spirit
	local a = Config.Fx.paths.Spirit.accent
	return Color3.fromRGB(c[1], c[2], c[3]), Color3.fromRGB(a[1], a[2], a[3])
end

-- Out of Body: the husk where the hero stood and the soul thread to the soul
local function husk(at: Vector3, dur: number, userId: number?, color: Color3, accent: Color3)
	local K = AbilityFx.kit()
	if not K then
		return
	end
	local floor = at - Vector3.new(0, 2.6, 0)
	-- kneeling, head bowed: torso, head and folded legs in a dull grey, lit only by its empty core
	local torso = K.part(
		Vector3.new(2, 2.2, 1),
		CFrame.new(floor + Vector3.new(0, 2.4, 0)) * CFrame.Angles(0.35, 0, 0),
		HUSK
	)
	local head =
		K.part(Vector3.one * 1.2, CFrame.new(floor + Vector3.new(0, 3.9, -0.5)), HUSK, Enum.PartType.Ball)
	local legs = K.part(Vector3.new(1.8, 1, 2), CFrame.new(floor + Vector3.new(0, 0.6, 0.3)), HUSK)
	local core = K.PIECE.glow(0.6, accent)
	core.CFrame = CFrame.new(floor + Vector3.new(0, 2.5, -0.55))
	for _, p in { torso, head, legs, core } do
		K.fade(p, 0.4, nil, dur)
	end
	local root = rootOf(userId)
	if root then
		-- the soul thread: a Beam between the husk's core and the soul (Roblox draws it; nothing runs a frame)
		local a0 = Instance.new("Attachment")
		a0.Parent = core
		local a1 = Instance.new("Attachment")
		a1.Parent = root
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = a0, a1
		b.Width0, b.Width1 = 0.25, 0.1
		b.Color = ColorSequence.new(accent, color)
		b.LightEmission = 1
		b.FaceCamera = true
		b.Segments = 8
		b.CurveSize0, b.CurveSize1 = 2, -2
		b.Parent = core
		task.delay(dur, function()
			b:Destroy()
			a1:Destroy()
		end)
	end
	FxLib.emit("soulfire", accent, floor + Vector3.new(0, 2.5, 0), 3, UP)
end

-- Spectral Double: a see-through double at the hero's shoulder for `dur` s (it follows the hero)
local doubles: { [number]: { parts: { BasePart }, untilT: number } } = {}
local function double(userId: number, dur: number, color: Color3, accent: Color3)
	local K = AbilityFx.kit()
	local root = rootOf(userId)
	if not K or not root then
		return
	end
	local old = doubles[userId]
	if old then
		for _, p in old.parts do
			p:Destroy()
		end
	end
	local shape = {
		{ Vector3.new(2, 2.6, 1), CFrame.new(0, 0.2, 0), Enum.PartType.Block },
		{ Vector3.one * 1.3, CFrame.new(0, 2.2, 0), Enum.PartType.Ball },
		{ Vector3.new(1.6, 2.4, 0.8), CFrame.new(0, -2.3, 0), Enum.PartType.Block },
	}
	local parts = {}
	for i, pc in shape do
		local p = K.part(pc[1], root.CFrame, if i == 2 then accent else color, pc[3])
		p.Material = Enum.Material.ForceField
		p.Transparency = 0.35
		table.insert(parts, p)
	end
	local rec = { parts = parts, untilT = os.clock() + dur }
	doubles[userId] = rec
	-- it trails the hero's shoulder a little behind, a beat late (its copies land a beat late too)
	local side = CFrame.new(-2.8, 0, 1.2)
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("SoulFx", function(dt)
		if os.clock() >= rec.untilT or not root.Parent or doubles[userId] ~= rec then
			conn:Disconnect()
			for _, p in parts do
				if p.Parent then
					K.fade(p, 0.3)
				end
			end
			if doubles[userId] == rec then
				doubles[userId] = nil
			end
			return
		end
		local goal = root.CFrame * side
		for i, p in parts do
			local want = goal * shape[i][2]
			p.CFrame = p.CFrame:Lerp(want, math.min(1, dt * 10))
		end
	end))
	FxLib.emit("wisp", accent, root.Position, 3, UP)
end

-- the double's copy: a ghost palm streaks from the double to each robot it hit
local function copyStrike(
	userId: number,
	from: Vector3,
	hits: { any },
	pos: (number) -> Vector3?,
	accent: Color3
)
	local K = AbilityFx.kit()
	if not K then
		return
	end
	local rec = doubles[userId]
	local o = if rec and rec.parts[1] and rec.parts[1].Parent then rec.parts[1].Position else from
	for i, h in hits do
		if i > 3 then
			break -- a big crowd: the first three draw
		end
		local to = pos(h[1]) or Vector3.new(h[5], h[6], h[7])
		local palm = K.part(Vector3.new(1.1, 0.4, 1.3), CFrame.lookAt(o, to), accent)
		palm.Material = Enum.Material.ForceField
		palm.Transparency = 0.25
		K.fade(palm, 0.15, { CFrame = CFrame.lookAt(to, to + (to - o)) }, 0)
		K.beam(o, to, 0.1, WHITE, 0.15)
	end
end

-- Core Rip: the core tears out of the robot and flies to the hero's hand
local function rip(from: Vector3, to: Vector3, color: Color3, accent: Color3)
	local K = AbilityFx.kit()
	if not K then
		return
	end
	local core = K.PIECE.soulcore(1.6, color)
	core.CFrame = CFrame.new(from)
	local glow = K.PIECE.glow(0.8, accent)
	glow.CFrame = CFrame.new(from)
	for _, p in { core, glow } do
		TweenService:Create(
			p,
			TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ CFrame = CFrame.new(to) }
		):Play()
		K.fade(p, 0.1, nil, 0.16)
	end
	K.beam(from, to, 0.15, accent, 0.2)
	FxLib.emit("spark", accent, from, 5)
	FxLib.emit("soulfire", color, from, 3, UP)
end

-- Soul Harvest: a fallen robot's core flies up and into its reaper
local function harvest(at: Vector3, userId: number?, color: Color3, accent: Color3)
	local K = AbilityFx.kit()
	local root = rootOf(userId)
	if not K then
		return
	end
	local to = if root then root.Position else at + Vector3.new(0, 6, 0)
	local mid = at:Lerp(to, 0.5) + Vector3.new(0, 5, 0)
	local core = K.PIECE.soulcore(1.3, color)
	core.CFrame = CFrame.new(at)
	local up =
		TweenService:Create(core, TweenInfo.new(0.2, Enum.EasingStyle.Quad), { CFrame = CFrame.new(mid) })
	up:Play()
	up.Completed:Once(function()
		if core.Parent then
			local p = rootOf(userId)
			local goal = if p then p.Position else to
			K.fade(core, 0.2, { CFrame = CFrame.new(goal), Size = core.Size * 0.4 })
			task.delay(0.2, function()
				FxLib.emit("soulfire", accent, goal, 3, UP)
			end)
		end
	end)
end

-- One Soul result (CombatClient.onResult). kinds: CombatService.KIND numbers. pos: a robot's drawn position.
function SoulFx.result(row: any, r: any, K: { [string]: number }, pos: (number) -> Vector3?)
	if not row or row.set ~= "Spirit" then
		return
	end
	local color, accent = colors()
	if r.k == K.CAST then
		if row.husk and r.c then
			husk(r.c, r.dur or row.duration or 5, r.a, color, accent)
		elseif row.buff == "mirror" then
			double(r.a, r.dur or row.duration or 6, color, accent)
		elseif row.core and r.x and r.x ~= 0 then
			local from = pos(r.x)
			local hand = r.o
			if from and hand then
				rip(from, hand, color, accent)
			end
		end
	elseif r.k == K.ECHO and row.buff == "mirror" and r.h then
		copyStrike(r.a, r.o, r.h, pos, accent)
	elseif r.k == K.END and r.x == HARVEST_MARK and r.c then
		harvest(r.c, r.p, color, accent)
	end
end

return SoulFx
