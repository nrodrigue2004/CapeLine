-- LimbFx: robots coming apart (nate's overhaul doc 3D, 2026-12-25: dismemberment, "since they're robots"; Shared.LimbRules,
-- Config.Brawl.limbs). The server says which limbs a robot has lost (EnemyBuffer's limb byte); this hides everything that
-- hangs on them, throws the limb off as a real piece (its own parts, inside the debris budget) and shows what is left: a
-- metal cap, cut wires by preset, a spray of sparks and then a drip. Metal and sparks only, never anything else.
-- The hiding is LocalTransparencyModifier, so it needs no say in the colours and flags EnemyRenderer keeps.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbRules = require(Shared:WaitForChild("LimbRules"))
local MeshFix = require(Shared:WaitForChild("MeshFix"))
local NpcRig = require(Shared:WaitForChild("NpcRig"))
local QualityController = require(script.Parent.Parent.Controllers.QualityController)
local DebrisBudget = require(script.Parent.DebrisBudget)
local FxLib = require(script.Parent.FxLib)

local LimbFx = {}
LimbFx.sound = nil :: ((at: Vector3) -> ())? -- (BrawlFx sets it: the crunch as a limb goes)

LimbFx.taken = {} :: { [number]: number } -- robot id -> when its arm was torn off into someone's hands (BrawlFx)

local L = Config.Brawl.limbs
local JOINT =
	{ [1] = "Neck", [2] = "LeftShoulder", [4] = "RightShoulder", [8] = "LeftHip", [16] = "RightHip" }
local WIRES = { Color3.fromRGB(210, 60, 50), Color3.fromRGB(60, 130, 220), Color3.fromRGB(235, 190, 60) }
local STEEL = Color3.fromRGB(96, 100, 110)
local SPARK = Color3.fromRGB(255, 214, 120)
local KEEP = { SpecialMesh = true, Decal = true, Texture = true, SurfaceAppearance = true }

type Stump = { cap: BasePart, parts: { BasePart }, sparks: ParticleEmitter }
type Torn = { mask: number, on: { [number]: { BasePart } }, stumps: { [number]: Stump } }
local torn: { [any]: Torn } = setmetatable({}, { __mode = "k" }) :: any

local limbOf: { [string]: number } = {}
for bit, names in LimbRules.PARTS do
	for _, n in names do
		limbOf[n] = bit
	end
end

-- every part of the rig by the limb it hangs on (the shell, the bones under it, the clothes' handles, a held gun)
local function parts(rig: NpcRig.Rig): { [number]: { BasePart } }
	local up: { [BasePart]: BasePart } = {}
	for _, d in rig.model:GetDescendants() do
		if (d:IsA("JointInstance") or d:IsA("WeldConstraint")) and (d :: any).Part0 and (d :: any).Part1 then
			local a, b = (d :: any).Part0, (d :: any).Part1
			if limbOf[b.Name] and not limbOf[a.Name] and not d:IsA("Motor6D") then
				a, b = b, a
			end
			up[b] = up[b] or a
		end
	end
	local out: { [number]: { BasePart } } = { [1] = {}, [2] = {}, [4] = {}, [8] = {}, [16] = {} }
	for _, p in rig.model:GetDescendants() do
		if p:IsA("BasePart") and p ~= rig.root then
			local at: BasePart? = p
			local n = 0
			while at and not limbOf[at.Name] and n < 8 do
				at = up[at]
				n += 1
			end
			local bit = at and limbOf[at.Name]
			if bit then
				table.insert(out[bit], p)
			end
		end
	end
	return out
end

local function plain(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
end

-- the metal cap, wires and spark emitter at a joint
local function stump(body: any, bit: number): Stump?
	local joint = body.rig.motors[JOINT[bit]]
	local host = joint and joint.Part0
	if not joint or not host then
		return nil
	end
	local limb = joint.Part1
	local w = if limb then math.min(limb.Size.X, limb.Size.Z) else 1
	-- out of the body: from the joint toward the limb's middle
	local away = if bit == 1
		then Vector3.yAxis
		elseif bit >= 8 then -Vector3.yAxis
		else Vector3.new(if bit == 2 then -1 else 1, 0, 0)
	local base = MeshFix.of(host) * joint.C0 -- in the drawn frame
	local cap = Instance.new("Part")
	cap.Name = "Stump"
	cap.Shape = Enum.PartType.Cylinder
	cap.Size = Vector3.new(w * 0.35, w * 0.62, w * 0.62)
	cap.Material = Enum.Material.DiamondPlate
	cap.Color = STEEL
	plain(cap)
	local turn = CFrame.lookAt(
		Vector3.zero,
		away,
		if math.abs(away.Y) > 0.5 then Vector3.xAxis else Vector3.yAxis
	) * CFrame.Angles(0, math.pi / 2, 0)
	local at = CFrame.new(base.Position) * turn
	NpcRig.fix(body.rig, host.Name, cap, at)
	local list = { cap }
	local core = Instance.new("Part")
	core.Name = "StumpCore"
	core.Shape = Enum.PartType.Cylinder
	core.Size = Vector3.new(w * 0.4, w * 0.3, w * 0.3)
	core.Material = Enum.Material.Neon
	core.Color = body.glow or SPARK
	plain(core)
	NpcRig.fix(body.rig, host.Name, core, at)
	table.insert(list, core)
	for i = 1, L.stump.wires[QualityController.name] or 0 do
		local wire = Instance.new("Part")
		wire.Name = "StumpWire"
		wire.Size = Vector3.new(w * 0.5, 0.09, 0.09)
		wire.Material = Enum.Material.SmoothPlastic
		wire.Color = WIRES[(i - 1) % #WIRES + 1]
		plain(wire)
		local a = i / 3 * math.pi * 2
		NpcRig.fix(
			body.rig,
			host.Name,
			wire,
			at
				* CFrame.new(0, math.cos(a) * w * 0.2, math.sin(a) * w * 0.2)
				* CFrame.Angles(0, math.sin(a) * 0.7, math.cos(a) * 0.7)
				* CFrame.new(w * 0.35, 0, 0)
		)
		table.insert(list, wire)
	end
	local e = Instance.new("ParticleEmitter")
	e.Name = "StumpSparks"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(SPARK)
	e.LightEmission = 1
	e.Size = NumberSequence.new(0.35, 0)
	e.Lifetime = NumberRange.new(0.25, 0.5)
	e.Speed = NumberRange.new(9, 17)
	e.Acceleration = Vector3.new(0, -45, 0)
	e.SpreadAngle = Vector2.new(35, 35)
	e.EmissionDirection = Enum.NormalId.Right
	e.Rate = 0
	e.Parent = cap
	return { cap = cap, parts = list, sparks = e }
end

-- the limb itself, off and away
local function throwPiece(body: any, bit: number, folder: Instance)
	local want = LimbRules.PARTS[bit]
	local P = L.piece
	local n = DebrisBudget.take(#want)
	if n <= 0 then
		return
	end
	local main: BasePart? = nil
	local all: { BasePart } = {}
	for i = 1, n do
		local src = body.rig.parts[want[i]]
		if src and src.Transparency < 1 then
			local p = MeshFix.clone(src)
			for _, c in p:GetChildren() do
				if not KEEP[c.ClassName] then
					c:Destroy()
				end
			end
			p.LocalTransparencyModifier = 0
			p.Anchored = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.CanCollide = main == nil
			p.CustomPhysicalProperties = PhysicalProperties.new(0.4, 0.8, 0.35)
			p.CFrame = src.CFrame
			local m = main
			if m then
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1 = m, p
				w.Parent = p
			else
				main = p
			end
			table.insert(all, p)
		end
	end
	local m = main
	if m then
		local away = m.Position - body.rig.root.Position
		away = Vector3.new(away.X, 0, away.Z)
		away = if away.Magnitude > 0.05 then away.Unit else body.rig.root.CFrame.RightVector
		away = (away + Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 0.9).Unit
		m.AssemblyLinearVelocity = away * (P.speed[1] + math.random() * (P.speed[2] - P.speed[1]))
			+ Vector3.yAxis * P.up * (0.7 + math.random() * 0.6)
		m.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
			* 26
		for _, p in all do
			p.Parent = folder
		end
		FxLib.emit("bolt", STEEL, m.Position, 4, Vector3.yAxis)
	end
	task.delay(P.life, function()
		for _, p in all do
			p:Destroy()
		end
		DebrisBudget.give(n)
	end)
end

function LimbFx.clear(body: any)
	local t = torn[body.rig]
	if not t or t.mask == 0 then
		return
	end
	t.mask = 0
	for _, list in t.on do
		for _, p in list do
			p.LocalTransparencyModifier = 0
		end
	end
	for _, s in t.stumps do
		s.sparks.Enabled = false
		s.sparks.Rate = 0
		for _, p in s.parts do
			p.LocalTransparencyModifier = 1
		end
	end
end

-- Make the drawn robot match `mask`. fresh: it was drawn whole a moment ago (the limb flies and the stump sprays); a
-- robot that arrives already torn just stands there torn
function LimbFx.set(body: any, id: number, mask: number, fresh: boolean, folder: Instance)
	local t = torn[body.rig]
	local was = if t then t.mask else 0
	if was == mask then
		return
	end
	if not t then
		t = { mask = 0, on = parts(body.rig), stumps = {} }
		torn[body.rig] = t :: Torn
	end
	local T = t :: Torn
	if bit32.band(was, bit32.bnot(mask)) ~= 0 then
		LimbFx.clear(body)
		was = 0
	end
	T.mask = mask
	for bit, list in T.on do
		if bit32.band(mask, bit) ~= 0 and bit32.band(was, bit) == 0 then
			local taken = LimbFx.taken[id]
			if taken and os.clock() - taken < 1.5 and bit32.band(bit, LimbRules.ARMS) ~= 0 then
				LimbFx.taken[id] = nil -- (a hero is holding that one)
			elseif fresh then
				throwPiece(body, bit, folder)
			end
			for _, p in list do
				p.LocalTransparencyModifier = 1
			end
			local s = T.stumps[bit]
			if not s then
				s = stump(body, bit) :: Stump
				T.stumps[bit] = s
			end
			if s then
				for _, p in s.parts do
					p.LocalTransparencyModifier = 0
				end
				s.sparks.Enabled = true
				if fresh then
					s.sparks:Emit(14)
					s.sparks.Rate = 40
					if LimbFx.sound then
						LimbFx.sound(s.cap.Position)
					end
				end
				task.delay(if fresh then L.stump.spray else 0, function()
					if T.mask == mask and s.sparks.Parent then
						s.sparks.Rate = 2 / L.stump.drip
					end
				end)
			end
		end
	end
end

-- The mask drawn now (0: whole)
function LimbFx.maskOf(body: any): number
	local t = torn[body.rig]
	return if t then t.mask else 0
end

return LimbFx
