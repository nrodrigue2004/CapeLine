-- EyeBeamFx: eye beams (nate 2026-11-21 03:04Z: "Yes we should have eye beams for sure"; Everything Left 769;
-- Shared.EyeBeams, Config.Combat.eyeBeam). A hero who picked BEAMS FROM: EYES fires its beam and ray powers from the
-- eyes: the eyes glow (swelling through a wind-up), two thin rays leave the eyes and meet a few studs out, and the
-- power's own beam (CombatFx: Light Lance, Prism Beam, Freeze Beam, Dragon Blast, Heavenfall Beam, Psi Bolt) carries
-- on from that meeting point. The glow sits on the face's front: on a mask or helmet it moves out to the piece's
-- front, so a covered face still glows. Everyone sees it: others' casts read the BeamFrom attribute.
-- Looks only: the server aims from the same eye point (CombatService castOrigin), the numbers never change.
-- Particles come from FxLib's pool and budget; the spark counts follow QualityController's preset.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local EyeBeams = require(Shared:WaitForChild("EyeBeams"))
local Config = require(ReplicatedStorage:WaitForChild("Config"))

local FxLib = require(script.Parent.FxLib)
local QualityController = require(script.Parent.Parent.Controllers.QualityController)

local EyeBeamFx = {}

local E = Config.Combat.eyeBeam
local G = E.glow
local WHITE = Color3.new(1, 1, 1)
local RIG_PARTS = {
	Head = true,
	UpperTorso = true,
	LowerTorso = true,
	HumanoidRootPart = true,
	LeftUpperArm = true,
	LeftLowerArm = true,
	LeftHand = true,
	RightUpperArm = true,
	RightLowerArm = true,
	RightHand = true,
	LeftUpperLeg = true,
	LeftLowerLeg = true,
	LeftFoot = true,
	RightUpperLeg = true,
	RightLowerLeg = true,
	RightFoot = true,
}

local folder: Instance? = nil

-- Does this caster fire this row from its eyes? (the BeamFrom attribute the server sets on every player)
function EyeBeamFx.uses(userId: number?, row: any?): boolean
	local p = userId and Players:GetPlayerByUserId(userId)
	return p ~= nil and EyeBeams.uses(Config, p:GetAttribute("BeamFrom"), row)
end

function EyeBeamFx.charOf(userId: number?): Model?
	local p = userId and Players:GetPlayerByUserId(userId)
	return p and p.Character
end

-- The face's front, mask or helmet included (cached a few seconds per body: looks change rarely)
local fronts: { [Model]: { at: number, front: number } } = setmetatable({}, { __mode = "k" }) :: any
local function frontOf(char: Model, head: BasePart): number
	local c = fronts[char]
	local now = os.clock()
	if c and now - c.at < 3 then
		return c.front
	end
	local list = {}
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") and not RIG_PARTS[d.Name] and d.Transparency < 0.95 then
			local rel = head.CFrame:PointToObjectSpace(d.Position)
			if math.abs(rel.X) < head.Size.X and math.abs(rel.Y) < head.Size.Y and rel.Z < 0.2 then
				-- a piece over the face: its front, along the head's look (-Z)
				local half = d.Size.Magnitude * 0.3
				table.insert(list, -rel.Z + math.min(half, d.Size.Z * 0.5 + 0.05))
			end
		end
	end
	local f = EyeBeams.glowFront(head.Size.Z, list)
	fronts[char] = { at = now, front = f }
	return f
end

-- The two eyes in the world (left, right) and their centre, or nil without a head
function EyeBeamFx.eyes(char: Model?): (Vector3?, Vector3?, Vector3?)
	local head = char and char:FindFirstChild("Head") :: BasePart?
	if not char or not head or not head:IsA("BasePart") then
		return nil, nil, nil
	end
	local f = frontOf(char, head)
	local s = head.Size.Y / 1.277 -- the hero head's height at scale 1 (Config.HeroRig)
	local up = E.eyeUp * s
	local apart = E.apart * s
	local cf = head.CFrame
	return cf:PointToWorldSpace(Vector3.new(-apart, up, -f)),
		cf:PointToWorldSpace(Vector3.new(apart, up, -f)),
		cf:PointToWorldSpace(Vector3.new(0, up, -f))
end

-- The eye centre now (a function for CombatFx's held beams and wind-ups), falling back to `fallback`
function EyeBeamFx.centreFn(char: Model?, fallback: () -> Vector3?): () -> Vector3?
	return function()
		local _, _, c = EyeBeamFx.eyes(char)
		return c or fallback()
	end
end

-- Where the twin rays meet on the way to `to` (the power's own beam starts there)
function EyeBeamFx.mergePoint(char: Model?, to: Vector3): Vector3?
	local _, _, c = EyeBeamFx.eyes(char)
	if not c then
		return nil
	end
	local d = to - c
	local x, y, z = EyeBeams.merge(Config, c.X, c.Y, c.Z, d.X, d.Y, d.Z, d.Magnitude)
	return Vector3.new(x, y, z)
end

local function ball(color: Color3, size: number): Part
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = Vector3.one * size
	p.Parent = folder or Workspace
	return p
end

local function strip(color: Color3): (Beam, Attachment, Attachment)
	local terrain: Instance = Workspace:FindFirstChildOfClass("Terrain") or folder or Workspace
	local a0 = Instance.new("Attachment")
	a0.Name = "EyeRay0"
	a0.Parent = terrain
	local a1 = Instance.new("Attachment")
	a1.Name = "EyeRay1"
	a1.Parent = terrain
	local b = Instance.new("Beam")
	b.Name = "EyeRay"
	b.Attachment0, b.Attachment1 = a0, a1
	b.FaceCamera = true
	b.Width0, b.Width1 = E.twinWidth[1], E.twinWidth[2]
	b.LightEmission = 1
	b.Brightness = 3
	b.Segments = 1
	b.Color = ColorSequence.new(WHITE, color)
	b.Transparency = NumberSequence.new(0)
	local tex = Config.Fx.energyBeam and Config.Fx.energyBeam.texture or 0
	if tex > 0 then
		b.Texture = "rbxassetid://" .. tostring(tex)
		b.TextureMode = Enum.TextureMode.Wrap
		b.TextureLength = 3
		b.TextureSpeed = 4
	end
	b.Parent = terrain
	return b, a0, a1
end

local function sparks(): number
	return E.sparks[QualityController.name] or E.sparks.medium
end

-- The glowing eyes for `duration` s: they swell to windupSize over a wind-up (windup true), else flash at full
-- size; a white lens streak across both at the peak, and a light on the face. Masks and helmets glow at their
-- front. Stops early when the body goes.
function EyeBeamFx.glow(char: Model?, duration: number, color: Color3, style: string?, windup: boolean?)
	if not char then
		return
	end
	local l0, r0 = EyeBeamFx.eyes(char)
	if not l0 or not r0 then
		return
	end
	local anime = style == "Anime"
	local left = ball(if anime then WHITE else color, G.size)
	local right = ball(if anime then WHITE else color, G.size)
	local core = if anime then nil else ball(WHITE, G.size * 0.45)
	local core2 = if anime then nil else ball(WHITE, G.size * 0.45)
	local flare = Instance.new("Part")
	flare.Anchored, flare.CanCollide, flare.CanQuery, flare.CanTouch = true, false, false, false
	flare.CastShadow = false
	flare.Material = Enum.Material.Neon
	flare.Color = if anime then WHITE else color:Lerp(WHITE, 0.5)
	flare.Size = Vector3.new(0.05, 0.05, 0.05)
	flare.Transparency = 1
	flare.Parent = folder or Workspace
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = G.light
	light.Brightness = 0
	light.Shadows = false
	light.Parent = left
	local start = os.clock()
	local nextSpark = 0
	local conn
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("EyeBeamFx", function()
		local t = os.clock() - start
		local l, r = EyeBeamFx.eyes(char)
		if not l or not r or t >= duration or not char.Parent then
			conn:Disconnect()
			left:Destroy()
			right:Destroy()
			flare:Destroy()
			if core then
				core:Destroy()
			end
			if core2 then
				core2:Destroy()
			end
			return
		end
		local k = if windup then math.clamp(t / math.max(0.05, duration), 0, 1) else 1
		local fadeOut = math.clamp((duration - t) / math.max(0.05, G.life), 0, 1)
		local size = (G.size + (G.windupSize - G.size) * k) * (0.9 + math.sin(t * 40) * 0.1)
		left.Size, right.Size = Vector3.one * size, Vector3.one * size
		left.CFrame, right.CFrame = CFrame.new(l), CFrame.new(r)
		left.Transparency = 0.1 + (1 - fadeOut) * 0.9
		right.Transparency = left.Transparency
		if core and core2 then
			core.Size, core2.Size = Vector3.one * size * 0.45, Vector3.one * size * 0.45
			core.CFrame, core2.CFrame = CFrame.new(l), CFrame.new(r)
			core.Transparency, core2.Transparency = left.Transparency, left.Transparency
		end
		light.Brightness = (1 + 3 * k) * fadeOut
		-- the lens streak across both eyes once the glow peaks
		local peak = k >= 0.85
		if peak then
			local mid = (l + r) / 2
			local across = (r - l)
			local len = G.flare * (0.8 + math.sin(t * 25) * 0.2)
			flare.Size = Vector3.new(0.06, 0.06, len)
			flare.CFrame = CFrame.lookAt(mid, mid + across)
			flare.Transparency = 0.2 + (1 - fadeOut) * 0.8
		else
			flare.Transparency = 1
		end
		if windup and t >= nextSpark then
			-- a gathering of motes into the eyes while it charges
			nextSpark = t + 0.2
			FxLib.emit("spark", color, (l + r) / 2, math.max(1, math.floor(sparks() * 0.5)))
		end
	end))
end

-- The twin rays from both eyes to where they meet (mergeFn: the meeting point now, nil to stop) for `duration` s
function EyeBeamFx.twin(
	char: Model?,
	mergeFn: () -> Vector3?,
	duration: number,
	color: Color3,
	style: string?
)
	if not char then
		return
	end
	local anime = style == "Anime"
	local bl, l0, l1 = strip(color)
	local br, r0, r1 = strip(color)
	if anime then
		bl.Width1, br.Width1 = E.twinWidth[2] * 0.6, E.twinWidth[2] * 0.6
	end
	local start = os.clock()
	local first = true
	local conn
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("EyeBeamFx", function()
		local t = os.clock() - start
		local l, r = EyeBeamFx.eyes(char)
		local m = mergeFn()
		if not l or not r or not m or t >= duration or not char.Parent then
			conn:Disconnect()
			for _, inst in { bl, br, l0, l1, r0, r1 } do
				inst:Destroy()
			end
			return
		end
		l0.Position, r0.Position = l, r
		l1.Position, r1.Position = m, m
		local fadeOut = math.clamp((duration - t) / math.max(0.05, G.life), 0, 1)
		local tr = NumberSequence.new(1 - fadeOut)
		bl.Transparency, br.Transparency = tr, tr
		if first then
			-- the eyes fire: a spark spray where the rays meet
			first = false
			FxLib.emit("spark", color, m, sparks(), m - (l + r) / 2)
			FxLib.emit("glow", color, m, 1)
		end
	end))
end

-- One instant eye shot toward `to` (a bolt, a chain's first ray, a line): the glow and the twin rays for `life` s.
-- Returns where the power's own beam should start (the meeting point), or nil without a head.
function EyeBeamFx.shot(char: Model?, to: Vector3, life: number, color: Color3, style: string?): Vector3?
	local m = EyeBeamFx.mergePoint(char, to)
	if not m then
		return nil
	end
	local fixed = m
	EyeBeamFx.glow(char, life + G.life, color, style, false)
	EyeBeamFx.twin(char, function()
		return EyeBeamFx.mergePoint(char, to) or fixed
	end, life, color, style)
	return m
end

function EyeBeamFx.init()
	folder = Workspace:FindFirstChild("Fx") or Workspace
end

return EyeBeamFx
